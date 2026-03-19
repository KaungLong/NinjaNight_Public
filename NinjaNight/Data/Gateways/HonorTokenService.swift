//
//  HonorTokenService.swift
//  NinjaNight
//
//  Created by Claude on 2026/02/10.
//  Firebase 榮譽標記管理服務
//

import Foundation
@preconcurrency import FirebaseDatabase

// MARK: - Protocol

protocol HonorTokenServiceProtocol {
    /// 更新 Host 權限（Host 轉移時動態切換）
    func updateHostMode(_ isHost: Bool)

    /// 初始化榮譽標記池（遊戲開始時調用）
    func initializeHonorTokenPool() async throws

    /// 給予玩家一個隨機榮譽標記
    /// - Parameters:
    ///   - playerId: 玩家 ID
    /// - Returns: 發放的榮譽標記，如果池子為空則返回 nil
    func giveHonorTokenToPlayer(_ playerId: String) async throws -> HonorToken?

    /// 獲取玩家的榮譽標記數量
    func getPlayerTokenCount(_ playerId: String) async throws -> Int

    /// 獲取所有玩家的總分（用於結算）
    func getAllPlayerScores() async throws -> [String: Int]

    /// 轉移榮譽標記（從一個玩家到另一個玩家）
    /// - Returns: 被轉移的榮譽標記，如果來源玩家沒有標記則返回 nil
    func transferHonorToken(from fromPlayerId: String, to toPlayerId: String) async throws -> HonorToken?

    /// 獲取我的榮譽標記列表
    func getMyTokens() async throws -> [HonorToken]

    /// 獲取我的總分
    func getMyTotalScore() async throws -> Int

    /// 獲取所有玩家的榮譽標記數量
    func getAllPlayerTokenCounts() async throws -> [String: Int]

    /// 獲取指定玩家的榮譽標記列表
    func getPlayerHonorTokens(_ playerId: String) async throws -> [HonorToken]

    /// 交換特定的榮譽標記（靈魂商販效果）
    func exchangeSpecificTokens(
        myPlayerId: String,
        myTokenId: String,
        theirTokenId: String,
        theirPlayerId: String
    ) async throws

    /// 交換隨機榮譽標記（靈魂商販效果）
    /// - Returns: 從對方隨機選擇的標記，如果對方沒有標記則返回 nil
    func exchangeRandomToken(
        myPlayerId: String,
        myTokenId: String,
        theirPlayerId: String
    ) async throws -> HonorToken?
}

// MARK: - Implementation

@MainActor
final class HonorTokenService: HonorTokenServiceProtocol {

    // MARK: - Properties

    private let database: DatabaseReference
    private let gameId: String
    private var isHost: Bool
    private let myPlayerId: String

    // MARK: - Initialization

    init(database: DatabaseReference, gameId: String, isHost: Bool, myPlayerId: String) {
        self.database = database
        self.gameId = gameId
        self.isHost = isHost
        self.myPlayerId = myPlayerId
    }

    func updateHostMode(_ isHost: Bool) {
        self.isHost = isHost
    }

    // MARK: - Public Methods

    func initializeHonorTokenPool() async throws {
        guard isHost else { throw GameSyncError.notHost }

        let pool = HonorTokenPool()
        let poolData = try encodeToDict(pool)

        try await database.child(FirebasePaths.honorTokenPool(gameId)).setValue(poolData)
        Logger.gameImportant("🎖️ [HonorToken] Initialized pool with \(pool.totalRemaining) tokens")
    }

    func giveHonorTokenToPlayer(_ playerId: String) async throws -> HonorToken? {
        guard isHost else { throw GameSyncError.notHost }

        // 1. 讀取當前標記池
        let poolPath = FirebasePaths.honorTokenPool(gameId)
        let poolRef = database.child(poolPath)
        let poolSnapshot = try await RealtimeDatabaseAccessor.snapshot(at: poolPath)

        guard let poolData = poolSnapshot.value as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: poolData),
              var pool = try? JSONDecoder().decode(HonorTokenPool.self, from: data) else {
            Logger.error("❌ Failed to read honor token pool")
            return nil
        }

        // 2. 從池子抽取一枚標記
        guard let token = pool.draw() else {
            Logger.warning("⚠️ Honor token pool is empty")
            return nil
        }

        // 3. 更新標記池
        let updatedPoolData = try encodeToDict(pool)
        try await poolRef.setValue(updatedPoolData)

        // 4. 讀取玩家當前標記（從 publicPlayers 讀取）
        let playerPath = FirebasePaths.playerPublic(gameId, playerId)
        let publicPlayerRef = database.child(playerPath)

        let playerSnapshot = try await RealtimeDatabaseAccessor.snapshot(at: playerPath)

        var tokens: [HonorToken] = []
        if let playerData = playerSnapshot.value as? [String: Any] {
            // 使用 Helper 方法處理 Firebase cache 問題
            let targetPlayerData = Self.extractPlayerData(from: playerData, playerId: playerId)
            // 使用 Helper 方法解析標記
            tokens = Self.parseHonorTokens(from: targetPlayerData)
        }

        // 5. 新增標記到玩家陣列
        tokens.append(token)

        // 6. 只更新 publicPlayers 的 honorTokens
        let tokenDataArray = try tokens.map { try encodeToDict($0) }
        try await publicPlayerRef.child("honorTokens").setValue(tokenDataArray)

        let totalScore = tokens.reduce(0) { $0 + $1.value.rawValue }
        Logger.gameImportant("🎁 Gave honor token (\(token.value.rawValue)分) to player \(playerId), total: \(tokens.count) tokens = \(totalScore) points")
        return token
    }

    func getPlayerTokenCount(_ playerId: String) async throws -> Int {
        // 從 publicPlayers 讀取 honorTokens 計算數量
        let playerPath = FirebasePaths.playerPublic(gameId, playerId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: playerPath)

        guard let rawData = snapshot.value as? [String: Any] else {
            return 0
        }

        // 使用 Helper 方法處理 Firebase cache 問題和標記解析
        let playerData = Self.extractPlayerData(from: rawData, playerId: playerId)
        let tokens = Self.parseHonorTokens(from: playerData)
        return tokens.count
    }

    func getAllPlayerScores() async throws -> [String: Int] {
        let publicPlayersPath = FirebasePaths.publicPlayers(gameId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: publicPlayersPath)

        guard let playersData = snapshot.value as? [String: Any] else {
            Logger.warning("⚠️ [HonorToken] No players data found")
            return [:]
        }

        var scores: [String: Int] = [:]

        for (playerId, _) in playersData {
            let tokens = try await getPlayerHonorTokens(playerId)
            let totalScore = tokens.reduce(0) { $0 + $1.value.rawValue }
            scores[playerId] = totalScore
        }

        Logger.game("🎖️ [HonorToken] All player scores: \(scores)")
        return scores
    }

    func transferHonorToken(from fromPlayerId: String, to toPlayerId: String) async throws -> HonorToken? {
        guard isHost else { throw GameSyncError.notHost }

        // 1. 讀取來源玩家的標記
        let sourcePath = FirebasePaths.playerPublic(gameId, fromPlayerId)
        let sourceRef = database.child(sourcePath)
        let sourceSnapshot = try await RealtimeDatabaseAccessor.snapshot(at: sourcePath)

        guard let rawSourceData = sourceSnapshot.value as? [String: Any] else {
            Logger.warning("⚠️ [Transfer] Source player \(fromPlayerId) data not found")
            return nil
        }

        // 使用 Helper 方法處理 Firebase cache 問題和標記解析
        let sourceData = Self.extractPlayerData(from: rawSourceData, playerId: fromPlayerId)
        var sourceTokens = Self.parseHonorTokens(from: sourceData)

        guard !sourceTokens.isEmpty else {
            Logger.warning("⚠️ [Transfer] Source player \(fromPlayerId) has no tokens")
            return nil
        }

        // 3. 隨機選取一個標記
        guard let transferredToken = sourceTokens.randomElement(),
              let tokenIndex = sourceTokens.firstIndex(where: { $0.id == transferredToken.id }) else {
            Logger.warning("⚠️ [Transfer] Failed to select random token")
            return nil
        }
        sourceTokens.remove(at: tokenIndex)

        // 4. 更新來源玩家的標記
        let updatedSourceTokens = try sourceTokens.map { try encodeToDict($0) }
        try await sourceRef.child("honorTokens").setValue(updatedSourceTokens)

        // 5. 讀取目標玩家的標記
        let targetPath = FirebasePaths.playerPublic(gameId, toPlayerId)
        let targetRef = database.child(targetPath)
        let targetSnapshot = try await RealtimeDatabaseAccessor.snapshot(at: targetPath)

        guard let rawTargetData = targetSnapshot.value as? [String: Any] else {
            Logger.warning("⚠️ [Transfer] Target player \(toPlayerId) data not found, creating new token list")
            // 如果沒有資料，直接寫入被偷的標記
            let newTargetTokens = [try encodeToDict(transferredToken)]
            try await targetRef.child("honorTokens").setValue(newTargetTokens)
            Logger.gameImportant("💰 [Transfer] Moved honor token (\(transferredToken.value.rawValue)分) from \(fromPlayerId) to \(toPlayerId)")
            return transferredToken
        }

        // 使用 Helper 方法處理 Firebase cache 問題和標記解析
        let targetData = Self.extractPlayerData(from: rawTargetData, playerId: toPlayerId)
        var targetTokens = Self.parseHonorTokens(from: targetData)

        // 6. 新增標記到目標玩家（附加而非覆蓋）
        targetTokens.append(transferredToken)
        let updatedTargetTokens = try targetTokens.map { try encodeToDict($0) }
        try await targetRef.child("honorTokens").setValue(updatedTargetTokens)

        Logger.gameImportant("💰 [Transfer] Moved honor token (\(transferredToken.value.rawValue)分) from \(fromPlayerId) to \(toPlayerId)")
        return transferredToken
    }

    func getMyTokens() async throws -> [HonorToken] {
        // 從 publicPlayers 讀取自己的 honorTokens
        let playerPath = FirebasePaths.playerPublic(gameId, myPlayerId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: playerPath)

        guard let playerData = snapshot.value as? [String: Any] else {
            return []
        }

        // 使用 Helper 方法處理 Firebase cache 問題和標記解析
        let targetData = Self.extractPlayerData(from: playerData, playerId: myPlayerId)
        return Self.parseHonorTokens(from: targetData)
    }

    func getMyTotalScore() async throws -> Int {
        let tokens = try await getMyTokens()
        return tokens.reduce(0) { $0 + $1.value.rawValue }
    }

    func getAllPlayerTokenCounts() async throws -> [String: Int] {
        let publicPlayersPath = FirebasePaths.publicPlayers(gameId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: publicPlayersPath)

        guard let playersData = snapshot.value as? [String: Any] else {
            return [:]
        }

        var counts: [String: Int] = [:]

        for (playerId, _) in playersData {
            let tokenCount = try await getPlayerTokenCount(playerId)
            counts[playerId] = tokenCount
        }

        return counts
    }

    func getPlayerHonorTokens(_ playerId: String) async throws -> [HonorToken] {
        // 從 publicPlayers 讀取玩家的 honorTokens
        let playerPath = FirebasePaths.playerPublic(gameId, playerId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: playerPath)

        guard let playerData = snapshot.value as? [String: Any] else {
            Logger.debug("🎖️ [HonorToken] No data found for \(playerId)")
            return []
        }

        // 使用 Helper 方法處理 Firebase cache 問題和標記解析
        let targetData = Self.extractPlayerData(from: playerData, playerId: playerId)
        let tokens = Self.parseHonorTokens(from: targetData)

        Logger.debug("🎖️ [HonorToken] Retrieved \(tokens.count) tokens for \(playerId)")
        return tokens
    }

    func exchangeSpecificTokens(
        myPlayerId: String,
        myTokenId: String,
        theirTokenId: String,
        theirPlayerId: String
    ) async throws {
        guard isHost else { throw GameSyncError.notHost }

        Logger.gameImportant("🔄 [SoulTrader] About to exchange: myPlayerId=\(myPlayerId), myTokenId=\(myTokenId), theirPlayerId=\(theirPlayerId), theirTokenId=\(theirTokenId)")

        // 1. 讀取我的標記
        let myPath = FirebasePaths.playerPublic(gameId, myPlayerId)
        let myRef = database.child(myPath)
        let mySnapshot = try await RealtimeDatabaseAccessor.snapshot(at: myPath)
        guard let myRawData = mySnapshot.value as? [String: Any] else {
            Logger.error("❌ [SoulTrader] My player \(myPlayerId) snapshot is nil")
            throw GameSyncError.dataNotFound
        }

        // 使用 Helper 方法處理 Firebase cache 問題
        let myData = Self.extractPlayerData(from: myRawData, playerId: myPlayerId)
        var myTokens = Self.parseHonorTokens(from: myData)

        guard !myTokens.isEmpty else {
            Logger.error("❌ [SoulTrader] My player \(myPlayerId) has no honorTokens")
            throw GameSyncError.dataNotFound
        }

        Logger.gameImportant("🔍 [SoulTrader] My tokens count: \(myTokens.count)")

        // 2. 讀取對方標記
        let theirPath = FirebasePaths.playerPublic(gameId, theirPlayerId)
        let theirRef = database.child(theirPath)
        let theirSnapshot = try await RealtimeDatabaseAccessor.snapshot(at: theirPath)
        guard let theirRawData = theirSnapshot.value as? [String: Any] else {
            Logger.error("❌ [SoulTrader] Their player \(theirPlayerId) snapshot is nil")
            throw GameSyncError.dataNotFound
        }

        // 使用 Helper 方法處理 Firebase cache 問題
        let theirData = Self.extractPlayerData(from: theirRawData, playerId: theirPlayerId)
        var theirTokens = Self.parseHonorTokens(from: theirData)

        guard !theirTokens.isEmpty else {
            Logger.error("❌ [SoulTrader] Their player \(theirPlayerId) has no honorTokens")
            throw GameSyncError.dataNotFound
        }

        Logger.gameImportant("🔍 [SoulTrader] Their tokens count: \(theirTokens.count)")

        // 3. 找到並移除我的指定標記
        guard let myTokenIndex = myTokens.firstIndex(where: { $0.id.uuidString == myTokenId }) else {
            Logger.error("❌ [SoulTrader] My token \(myTokenId) not found")
            throw GameSyncError.dataNotFound
        }
        let myRemovedToken = myTokens.remove(at: myTokenIndex)

        // 4. 找到並移除對方的指定標記
        guard let theirTokenIndex = theirTokens.firstIndex(where: { $0.id.uuidString == theirTokenId }) else {
            Logger.error("❌ [SoulTrader] Their token \(theirTokenId) not found")
            throw GameSyncError.dataNotFound
        }
        let theirRemovedToken = theirTokens.remove(at: theirTokenIndex)

        // 5. 交換：我得到對方的標記，對方得到我的標記
        myTokens.append(theirRemovedToken)
        theirTokens.append(myRemovedToken)

        // 6. 寫回 Firebase
        let myUpdatedTokens = try myTokens.map { try encodeToDict($0) }
        let theirUpdatedTokens = try theirTokens.map { try encodeToDict($0) }

        try await myRef.child("honorTokens").setValue(myUpdatedTokens)
        try await theirRef.child("honorTokens").setValue(theirUpdatedTokens)

        Logger.gameImportant("🔄 [SoulTrader] Exchanged tokens: my \(myTokenId) <-> their \(theirTokenId)")
    }

    func exchangeRandomToken(
        myPlayerId: String,
        myTokenId: String,
        theirPlayerId: String
    ) async throws -> HonorToken? {
        guard isHost else { throw GameSyncError.notHost }

        // 獲取對方的標記列表
        let theirTokens = try await getPlayerHonorTokens(theirPlayerId)
        guard !theirTokens.isEmpty else {
            Logger.warning("⚠️ [SoulTrader] Target has no tokens to exchange")
            return nil
        }

        // 隨機選擇對方的一個標記
        guard let randomToken = theirTokens.randomElement() else {
            Logger.error("❌ [SoulTrader] Token list unexpectedly empty for player \(theirPlayerId)")
            throw GameSyncError.invalidState("Empty token list after isEmpty check")
        }

        // 執行交換
        try await exchangeSpecificTokens(
            myPlayerId: myPlayerId,
            myTokenId: myTokenId,
            theirTokenId: randomToken.id.uuidString,
            theirPlayerId: theirPlayerId
        )

        return randomToken
    }

    // MARK: - Private Helpers

    private func encodeToDict<T: Encodable>(_ value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GameSyncError.encodingFailed
        }
        return dict
    }

    /// 解析 Firebase 標記資料（處理兩種格式）
    /// - Parameter dict: Firebase 字典
    /// - Returns: 解析後的標記陣列
    static func parseHonorTokens(from dict: [String: Any]) -> [HonorToken] {
        var tokens: [HonorToken] = []

        // 格式 1: [[String: Any]]
        if let tokensArray = dict["honorTokens"] as? [[String: Any]] {
            for tokenData in tokensArray {
                if let data = try? JSONSerialization.data(withJSONObject: tokenData),
                   let token = try? JSONDecoder().decode(HonorToken.self, from: data) {
                    tokens.append(token)
                }
            }
        }
        // 格式 2: [Any] (備用)
        else if let tokensArray = dict["honorTokens"] as? [Any] {
            for tokenData in tokensArray {
                if let tokenDict = tokenData as? [String: Any],
                   let data = try? JSONSerialization.data(withJSONObject: tokenDict),
                   let token = try? JSONDecoder().decode(HonorToken.self, from: data) {
                    tokens.append(token)
                }
            }
        }

        return tokens
    }

    /// Firebase SDK Cache Workaround: 提取正確的玩家資料
    /// - Parameters:
    ///   - rawData: Firebase 返回的原始資料
    ///   - playerId: 目標玩家 ID
    /// - Returns: 正確的玩家資料字典
    static func extractPlayerData(from rawData: [String: Any], playerId: String) -> [String: Any] {
        // getData() sometimes returns parent node instead of child
        if rawData.keys.contains(playerId) {
            Logger.warning("⚠️ Firebase cache returned parent node, extracting child for player \(playerId)")
            return rawData[playerId] as? [String: Any] ?? rawData
        }
        return rawData
    }
}
