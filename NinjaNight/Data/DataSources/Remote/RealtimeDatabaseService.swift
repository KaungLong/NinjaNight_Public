//
//  RealtimeDatabaseService.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation
@preconcurrency import FirebaseDatabase

// MARK: - RealtimeDatabaseError

enum RealtimeDatabaseError: Error, LocalizedError {
    case decodingFailed
    case invalidAction
    case notFound
    case writeFailed
    
    var errorDescription: String? {
        switch self {
        case .decodingFailed: return "Failed to decode data"
        case .invalidAction: return "Invalid action"
        case .notFound: return "Data not found"
        case .writeFailed: return "Failed to write data"
        }
    }
}

// MARK: - RealtimeDatabaseService

/// Firebase Realtime Database 服務
/// 處理遊戲狀態的即時同步
nonisolated final class RealtimeDatabaseService: @unchecked Sendable {

    // MARK: - Properties

    private let database: Database

    // MARK: - Initialization

    init() {
        // 公開版使用佔位 URL，請在本機替換為自己的 Firebase Realtime Database URL
        let databaseURL = Constants.Firebase.realtimeDatabaseURL
        self.database = Database.database(url: databaseURL)

        // 注意：isPersistenceEnabled 只能在首次使用 Database 前設定
        // 由於 App 中其他地方可能已使用 Database，這裡不再設定
        // 如需持久化，請在 FirebaseApp.configure() 後立即設定

        Logger.info("RealtimeDatabaseService initialized with URL: \(databaseURL)")
    }

    // MARK: - Private Helpers

    private func reference(at path: String) -> DatabaseReference {
        database.reference(withPath: path)
    }

    private func gamePath(_ gameId: String) -> String {
        "\(Constants.Firebase.Paths.games)/\(gameId)"
    }

    private func playersPath(_ gameId: String) -> String {
        "\(gamePath(gameId))/players"
    }

    private func playerPath(_ gameId: String, _ playerId: String) -> String {
        "\(playersPath(gameId))/\(playerId)"
    }

    private func actionsPath(_ gameId: String, round: Int, subPhase: ActionSubPhase) -> String {
        "\(gamePath(gameId))/actions/\(round)/\(subPhase.rawValue)"
    }

    private func draftPath(_ gameId: String, round: Int) -> String {
        "\(gamePath(gameId))/draft/\(round)"
    }

    private func removeObserver(at path: String, handle: DatabaseHandle) {
        reference(at: path).removeObserver(withHandle: handle)
    }

    /// 遊戲參照
    func gameRef(_ gameId: String) -> DatabaseReference {
        reference(at: gamePath(gameId))
    }

    /// 玩家參照
    func playerRef(_ gameId: String, _ playerId: String) -> DatabaseReference {
        reference(at: playerPath(gameId, playerId))
    }

    private func actionsRef(_ gameId: String, round: Int, subPhase: ActionSubPhase) -> DatabaseReference {
        reference(at: actionsPath(gameId, round: round, subPhase: subPhase))
    }

    // MARK: - Game State

    /// 建立遊戲狀態
    func createGameState(gameId: String, state: GameState) async throws {
        let data = try encodeGameState(state)
        try await gameRef(gameId).setValue(data)
        Logger.game("Game state created: \(gameId)")
    }

    /// 取得遊戲狀態
    func getGameState(gameId: String) async throws -> GameState? {
        let snapshot = try await gameRef(gameId).getData()
        guard let value = snapshot.value as? [String: Any] else {
            return nil
        }
        let state = try decodeGameState(from: value)
        Logger.game("Get game state: \(gameId)")
        return state
    }

    /// 更新遊戲階段
    func updatePhase(gameId: String, phase: GamePhase) async throws {
        try await gameRef(gameId).child("phase").setValue(phase.rawValue)
        try await updateTimestamp(gameId: gameId)
        Logger.game("Phase updated: \(phase.rawValue)")
    }

    /// 更新行動子階段
    func updateSubPhase(gameId: String, subPhase: ActionSubPhase) async throws {
        try await gameRef(gameId).child("subPhase").setValue(subPhase.rawValue)
        try await updateTimestamp(gameId: gameId)
        Logger.game("SubPhase updated: \(subPhase.rawValue)")
    }

    /// 更新倒數計時
    func updateCountdown(gameId: String, countdown: Int) async throws {
        try await gameRef(gameId).child("countdown").setValue(countdown)
        Logger.game("Countdown updated: \(countdown)")
    }

    /// 監聽遊戲狀態
    func observeGameState(gameId: String) -> AsyncStream<GameState> {
        AsyncStream { continuation in
            let path = gamePath(gameId)
            let ref = reference(at: path)
            let handle = ref.observe(.value) { [weak self] snapshot in
                guard let self = self,
                      let value = snapshot.value as? [String: Any],
                      let state = try? self.decodeGameState(from: value) else {
                    return
                }
                continuation.yield(state)
            }

            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(at: path, handle: handle)
            }

            Logger.game("Observing game state: \(gameId)")
        }
    }

    // MARK: - Player State

    /// 更新玩家狀態
    func updatePlayer(gameId: String, player: Player) async throws {
        let data = try encodePlayer(player)
        try await playerRef(gameId, player.id).setValue(data)
        try await updateTimestamp(gameId: gameId)
        Logger.game("Player updated: \(player.id)")
    }

    /// 設定玩家流派牌
    func setFactionCard(gameId: String, playerId: String, card: FactionCard) async throws {
        let data: [String: Any] = [
            "faction": card.faction.rawValue,
            "number": card.number
        ]
        try await playerRef(gameId, playerId).child("factionCard").setValue(data)
        try await updateTimestamp(gameId: gameId)
        Logger.game("Faction card set for player: \(playerId)")
    }

    /// 設定玩家手牌
    func setPlayerHand(gameId: String, playerId: String, hand: [NinjaCard]) async throws {
        let data = hand.map { card -> [String: Any] in
            ["type": card.type.rawValue, "number": card.number]
        }
        try await playerRef(gameId, playerId).child("hand").setValue(data)
        try await updateTimestamp(gameId: gameId)
        Logger.game("Hand set for player: \(playerId)")
    }

    /// 標記玩家死亡
    func killPlayer(gameId: String, playerId: String) async throws {
        try await playerRef(gameId, playerId).updateChildValues([
            "isAlive": false,
            "status": PlayerStatus.dead.rawValue
        ])
        try await updateTimestamp(gameId: gameId)
        Logger.game("Player killed: \(playerId)")
    }

    /// 監聽玩家變化
    func observePlayers(gameId: String) -> AsyncStream<[Player]> {
        AsyncStream { continuation in
            let path = playersPath(gameId)
            let ref = reference(at: path)
            let handle = ref.observe(.value) { [weak self] snapshot in
                guard let self = self else { return }
                var players: [Player] = []

                for child in snapshot.children {
                    guard let childSnapshot = child as? DataSnapshot,
                          let value = childSnapshot.value as? [String: Any],
                          let player = try? self.decodePlayer(from: value, id: childSnapshot.key) else {
                        continue
                    }
                    players.append(player)
                }

                continuation.yield(players)
            }

            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(at: path, handle: handle)
            }

            Logger.game("Observing players: \(gameId)")
        }
    }

    // MARK: - Actions

    /// 提交行動
    func submitAction(gameId: String, action: PlayerAction) async throws {
        guard let subPhase = action.cardType.actionSubPhase else {
            throw RealtimeDatabaseError.invalidAction
        }

        let data = try encodeAction(action)
        let ref = actionsRef(gameId, round: 1, subPhase: subPhase).child(action.id.uuidString)
        try await ref.setValue(data)
        Logger.game("Action submitted: \(action.cardType.rawValue)")
    }

    /// 取得行動記錄
    func getActions(gameId: String, round: Int) async throws -> [PlayerAction] {
        let snapshot = try await gameRef(gameId).child("actions").child("\(round)").getData()
        var actions: [PlayerAction] = []

        let subPhaseSnapshots = snapshot.children.allObjects.compactMap { $0 as? DataSnapshot }
        for subPhaseSnapshot in subPhaseSnapshots {
            let actionSnapshots = subPhaseSnapshot.children.allObjects.compactMap { $0 as? DataSnapshot }
            for actionSnapshot in actionSnapshots {
                guard let value = actionSnapshot.value as? [String: Any],
                      let action = try? decodeAction(from: value) else {
                    continue
                }
                actions.append(action)
            }
        }

        Logger.game("Get actions for round: \(round), count: \(actions.count)")
        return actions
    }

    /// 監聽行動
    func observeActions(gameId: String, subPhase: ActionSubPhase) -> AsyncStream<PlayerAction> {
        AsyncStream { continuation in
            let path = actionsPath(gameId, round: 1, subPhase: subPhase)
            let ref = reference(at: path)
            let handle = ref.observe(.childAdded) { [weak self] snapshot in
                guard let self = self,
                      let value = snapshot.value as? [String: Any],
                      let action = try? self.decodeAction(from: value) else {
                    return
                }
                continuation.yield(action)
            }

            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(at: path, handle: handle)
            }

            Logger.game("Observing actions for subPhase: \(subPhase.rawValue)")
        }
    }

    // MARK: - Draft Synchronization

    /// 輪抽階段參照
    private func draftRef(_ gameId: String, round: Int) -> DatabaseReference {
        reference(at: draftPath(gameId, round: round))
    }

    /// 送出輪抽選擇
    func submitDraftSelection(gameId: String, selection: DraftSelection) async throws {
        let data = try encodeDraftSelection(selection)
        try await draftRef(gameId, round: selection.round)
            .child(selection.playerId)
            .setValue(data)
        try await updateTimestamp(gameId: gameId)
        Logger.game("Draft selection submitted: player \(selection.playerId), round \(selection.round)")
    }

    /// 取得指定回合的所有輪抽選擇
    func getDraftSelections(gameId: String, round: Int) async throws -> [String: DraftSelection] {
        let ref = draftRef(gameId, round: round)
        Logger.game("🔍 Getting draft selections from path: \(ref.url)")
        
        // 使用 observeSingleEvent 代替 getData()，因為 getData 有時會返回父節點資料
        return try await withCheckedThrowingContinuation { continuation in
            ref.observeSingleEvent(of: .value) { snapshot in
                var selections: [String: DraftSelection] = [:]
                
                Logger.game("📥 observeSingleEvent - exists: \(snapshot.exists()), childrenCount: \(snapshot.childrenCount), key: \(snapshot.key)")
                
                // 確保我們在正確的節點上（key 應該是回合數字）
                if snapshot.key != "\(round)" {
                    Logger.game("⚠️ Unexpected snapshot key: \(snapshot.key), expected: \(round)")
                }
                
                for child in snapshot.children {
                    guard let childSnapshot = child as? DataSnapshot else {
                        Logger.game("⚠️ Failed to cast child to DataSnapshot")
                        continue
                    }
                    
                    // 跳過非玩家節點（例如如果意外包含其他資料）
                    guard !["countdown", "phase", "round", "players", "lastUpdate", "startedAt", "draft"].contains(childSnapshot.key) else {
                        Logger.game("⚠️ Skipping non-player key: \(childSnapshot.key)")
                        continue
                    }
                    
                    guard let value = childSnapshot.value as? [String: Any] else {
                        Logger.game("⚠️ Failed to cast value for key: \(childSnapshot.key)")
                        continue
                    }
                    
                    do {
                        let selection = try self.decodeDraftSelection(from: value, playerId: childSnapshot.key)
                        selections[childSnapshot.key] = selection
                        Logger.game("✅ Decoded selection for player: \(childSnapshot.key)")
                    } catch {
                        Logger.game("❌ Failed to decode selection for player \(childSnapshot.key): \(error)")
                    }
                }
                
                Logger.game("Got \(selections.count) draft selections for round \(round)")
                continuation.resume(returning: selections)
            } withCancel: { error in
                Logger.game("❌ getDraftSelections cancelled: \(error.localizedDescription)")
                continuation.resume(throwing: error)
            }
        }
    }

    /// 監聽輪抽回合是否完成（所有玩家都已選擇）
    func observeDraftRoundComplete(gameId: String, round: Int, playerIds: [String]) -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let path = draftPath(gameId, round: round)
            let ref = reference(at: path)
            let handle = ref.observe(.value) { snapshot in
                var submittedCount = 0
                for child in snapshot.children {
                    if let childSnapshot = child as? DataSnapshot,
                       playerIds.contains(childSnapshot.key) {
                        submittedCount += 1
                    }
                }

                let isComplete = submittedCount >= playerIds.count
                continuation.yield(isComplete)

                if isComplete {
                    Logger.game("Draft round \(round) complete: all \(playerIds.count) players submitted")
                }
            }

            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(at: path, handle: handle)
            }

            Logger.game("Observing draft round \(round) completion for \(playerIds.count) players")
        }
    }

    /// 監聽輪抽提交狀態（哪些玩家已提交）
    func observeDraftSubmissions(gameId: String, round: Int) -> AsyncStream<Set<String>> {
        AsyncStream { continuation in
            let path = draftPath(gameId, round: round)
            let ref = reference(at: path)
            Logger.game("📡 Setting up observer at path: \(ref.url)")
            
            let handle = ref.observe(.value) { snapshot in
                var submittedPlayerIds = Set<String>()
                Logger.game("📥 Received snapshot at \(ref.url), exists: \(snapshot.exists()), childrenCount: \(snapshot.childrenCount)")
                
                for child in snapshot.children {
                    if let childSnapshot = child as? DataSnapshot {
                        Logger.game("   - Found child key: \(childSnapshot.key)")
                        submittedPlayerIds.insert(childSnapshot.key)
                    }
                }
                continuation.yield(submittedPlayerIds)
            }

            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(at: path, handle: handle)
                Logger.game("🛑 Removed observer at path: \(path)")
            }

            Logger.game("Observing draft submissions for round \(round)")
        }
    }
    
    // MARK: - Initial Hand (發牌階段)
    
    /// 設定玩家的初始手牌（房主發牌時呼叫）
    func setPlayerInitialHand(gameId: String, playerId: String, cards: [NinjaCard]) async throws {
        let data = cards.map { card -> [String: Any] in
            ["type": card.type.rawValue, "number": card.number]
        }
        try await gameRef(gameId)
            .child("initialHands")
            .child(playerId)
            .setValue(data)
        Logger.game("Initial hand set for player \(playerId): \(cards.count) cards")
    }
    
    /// 監聽自己的初始手牌（所有玩家在發牌階段使用）
    func observePlayerInitialHand(gameId: String, playerId: String) -> AsyncStream<[NinjaCard]> {
        AsyncStream { continuation in
            let path = "\(gamePath(gameId))/initialHands/\(playerId)"
            let ref = reference(at: path)
            let handle = ref.observe(.value) { snapshot in
                var cards: [NinjaCard] = []
                
                if let cardsData = snapshot.value as? [[String: Any]] {
                    for cardData in cardsData {
                        if let typeRaw = cardData["type"] as? String,
                           let type = NinjaCardType(rawValue: typeRaw),
                           let number = cardData["number"] as? Int {
                            cards.append(NinjaCard(type: type, number: number))
                        }
                    }
                }
                
                if !cards.isEmpty {
                    continuation.yield(cards)
                    Logger.game("Received initial hand for player \(playerId): \(cards.count) cards")
                }
            }
            
            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(at: path, handle: handle)
            }
            
            Logger.game("Observing initial hand for player \(playerId)")
        }
    }

    /// 設定玩家的新手牌（房主用於分發傳牌後的手牌）
    func setPlayerDraftHand(gameId: String, playerId: String, round: Int, cards: [NinjaCard]) async throws {
        let data = cards.map { card -> [String: Any] in
            ["type": card.type.rawValue, "number": card.number]
        }
        try await draftRef(gameId, round: round)
            .child(playerId)
            .child("receivedCards")
            .setValue(data)
        Logger.game("Draft hand set for player \(playerId), round \(round): \(cards.count) cards")
    }

    /// 監聽自己收到的傳牌（非房主玩家用）
    func observeReceivedCards(gameId: String, playerId: String, round: Int) -> AsyncStream<[NinjaCard]> {
        AsyncStream { continuation in
            let path = "\(draftPath(gameId, round: round))/\(playerId)/receivedCards"
            let ref = reference(at: path)
            let handle = ref.observe(.value) { snapshot in
                var cards: [NinjaCard] = []

                if let cardsData = snapshot.value as? [[String: Any]] {
                    for cardData in cardsData {
                        if let typeRaw = cardData["type"] as? String,
                           let type = NinjaCardType(rawValue: typeRaw),
                           let number = cardData["number"] as? Int {
                            cards.append(NinjaCard(type: type, number: number))
                        }
                    }
                }

                if !cards.isEmpty {
                    continuation.yield(cards)
                    Logger.game("Received \(cards.count) cards for player \(playerId), round \(round)")
                }
            }

            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(at: path, handle: handle)
            }

            Logger.game("Observing received cards for player \(playerId), round \(round)")
        }
    }
    
    // MARK: - Final Hand (Round 2 Complete)
    
    /// 設定玩家的最終手牌（房主在 Round 2 完成後呼叫）
    func setPlayerFinalHand(gameId: String, playerId: String, cards: [NinjaCard]) async throws {
        let data: [String: Any] = [
            "cards": cards.map { card -> [String: Any] in
                ["type": card.type.rawValue, "number": card.number]
            },
            "timestamp": ServerValue.timestamp()
        ]
        try await gameRef(gameId)
            .child("finalHands")
            .child(playerId)
            .setValue(data)
        Logger.game("Final hand set for player \(playerId): \(cards.count) cards")
    }
    
    /// 監聽自己的最終手牌（非房主玩家用）
    /// 使用時間戳確保只響應新寫入的數據
    func observeFinalHand(gameId: String, playerId: String) -> AsyncStream<[NinjaCard]> {
        let startTime = Date().timeIntervalSince1970 * 1000  // 開始監聽的時間（毫秒）
        
        return AsyncStream { continuation in
            let path = "\(gamePath(gameId))/finalHands/\(playerId)"
            let ref = reference(at: path)
            Logger.game("🔄 Starting to observe final hand for player \(playerId), startTime: \(startTime)")
            
            let handle = ref.observe(.value) { snapshot in
                guard snapshot.exists() else {
                    Logger.game("📭 Final hand snapshot doesn't exist yet for \(playerId)")
                    return
                }
                
                guard let snapshotData = snapshot.value as? [String: Any] else {
                    Logger.game("📭 Final hand snapshot has invalid format for \(playerId)")
                    return
                }
                
                // 檢查時間戳，確保是新寫入的數據
                if let timestamp = snapshotData["timestamp"] as? Double {
                    Logger.game("📦 Received final hand with timestamp: \(timestamp), startTime: \(startTime)")
                    
                    // 只處理在開始監聽之後寫入的數據
                    guard timestamp >= startTime - 5000 else {  // 給 5 秒容錯
                        Logger.game("⏭️ Skipping old final hand data (timestamp too old)")
                        return
                    }
                } else {
                    Logger.game("⚠️ Final hand has no timestamp, processing anyway")
                }
                
                // 解析卡牌數據
                guard let cardsData = snapshotData["cards"] as? [[String: Any]] else {
                    Logger.game("❌ Failed to parse cards from final hand")
                    return
                }
                
                var cards: [NinjaCard] = []
                for cardData in cardsData {
                    if let typeRaw = cardData["type"] as? String,
                       let type = NinjaCardType(rawValue: typeRaw),
                       let number = cardData["number"] as? Int {
                        cards.append(NinjaCard(type: type, number: number))
                    }
                }
                
                if !cards.isEmpty {
                    Logger.game("✅ Received final hand for player \(playerId): \(cards.map { $0.displayText })")
                    continuation.yield(cards)
                }
            }
            
            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(at: path, handle: handle)
                Logger.game("🛑 Stopped observing final hand for player \(playerId)")
            }
        }
    }

    // MARK: - Cleanup

    /// 刪除遊戲資料
    func deleteGame(gameId: String) async throws {
        try await gameRef(gameId).removeValue()
        Logger.game("Game deleted: \(gameId)")
    }

    // MARK: - Private: Timestamp

    private func updateTimestamp(gameId: String) async throws {
        try await gameRef(gameId).child("lastUpdate").setValue(ServerValue.timestamp())
    }
}

// MARK: - Encoding

nonisolated extension RealtimeDatabaseService {

    nonisolated private func encodeGameState(_ state: GameState) throws -> [String: Any] {
        var data: [String: Any] = [
            "phase": state.phase.rawValue,
            "round": state.round,
            "countdown": state.countdown,
            "startedAt": state.startedAt.timeIntervalSince1970,
            "lastUpdate": ServerValue.timestamp()
        ]

        if let subPhase = state.subPhase {
            data["subPhase"] = subPhase.rawValue
        }

        // Encode players
        var playersData: [String: [String: Any]] = [:]
        for player in state.players {
            playersData[player.id] = try encodePlayer(player)
        }
        data["players"] = playersData

        return data
    }

    nonisolated private func encodePlayer(_ player: Player) throws -> [String: Any] {
        var data: [String: Any] = [
            "userId": player.userId,
            "displayName": player.displayName,
            "isHost": player.isHost,
            "isReady": player.isReady,
            "isAlive": player.isAlive,
            "honorPoints": player.honorPoints,
            "status": player.status.rawValue,
            "lastSeen": player.lastSeen.timeIntervalSince1970
        ]

        if let factionCard = player.factionCard {
            data["factionCard"] = [
                "faction": factionCard.faction.rawValue,
                "number": factionCard.number
            ]
        }

        data["hand"] = player.hand.map { card -> [String: Any] in
            ["type": card.type.rawValue, "number": card.number]
        }

        return data
    }

    nonisolated private func encodeAction(_ action: PlayerAction) throws -> [String: Any] {
        var data: [String: Any] = [
            "id": action.id.uuidString,
            "playerId": action.playerId,
            "cardType": action.cardType.rawValue,
            "subPhase": action.subPhase.rawValue,
            "timestamp": action.timestamp.timeIntervalSince1970
        ]

        if let targetId = action.targetId {
            data["targetId"] = targetId
        }

        if let secondTargetId = action.secondTargetId {
            data["secondTargetId"] = secondTargetId
        }

        if let tricksterNumber = action.tricksterNumber {
            data["tricksterNumber"] = tricksterNumber
        }

        return data
    }

    nonisolated private func encodeDraftSelection(_ selection: DraftSelection) throws -> [String: Any] {
        let keptCardData: [String: Any] = [
            "type": selection.keptCard.type.rawValue,
            "number": selection.keptCard.number
        ]

        let cardsToPassData = selection.cardsToPass.map { card -> [String: Any] in
            ["type": card.type.rawValue, "number": card.number]
        }

        return [
            "playerId": selection.playerId,
            "round": selection.round,
            "selectedCardIndex": selection.selectedCardIndex,
            "keptCard": keptCardData,
            "cardsToPass": cardsToPassData,
            "timestamp": selection.timestamp.timeIntervalSince1970
        ]
    }
}

// MARK: - Decoding

nonisolated extension RealtimeDatabaseService {

    nonisolated private func decodeGameState(from data: [String: Any]) throws -> GameState {
        guard let phaseRaw = data["phase"] as? String,
              let phase = GamePhase(rawValue: phaseRaw),
              let round = data["round"] as? Int,
              let countdown = data["countdown"] as? Int,
              let startedAtTimestamp = data["startedAt"] as? Double else {
            throw RealtimeDatabaseError.decodingFailed
        }

        let subPhase: ActionSubPhase?
        if let subPhaseRaw = data["subPhase"] as? Int {
            subPhase = ActionSubPhase(rawValue: subPhaseRaw)
        } else {
            subPhase = nil
        }

        var players: [Player] = []
        if let playersData = data["players"] as? [String: [String: Any]] {
            for (playerId, playerData) in playersData {
                if let player = try? decodePlayer(from: playerData, id: playerId) {
                    players.append(player)
                }
            }
        }

        let lastUpdate: Date
        if let lastUpdateTimestamp = data["lastUpdate"] as? Double {
            lastUpdate = Date(timeIntervalSince1970: lastUpdateTimestamp / 1000)
        } else {
            lastUpdate = Date()
        }

        return GameState(
            phase: phase,
            subPhase: subPhase,
            round: round,
            countdown: countdown,
            players: players,
            discardPile: [],
            actionHistory: [],
            startedAt: Date(timeIntervalSince1970: startedAtTimestamp),
            lastUpdate: lastUpdate
        )
    }

    nonisolated private func decodePlayer(from data: [String: Any], id: String) throws -> Player {
        guard let userId = data["userId"] as? String,
              let displayName = data["displayName"] as? String,
              let isHost = data["isHost"] as? Bool,
              let isReady = data["isReady"] as? Bool,
              let isAlive = data["isAlive"] as? Bool,
              let honorPoints = data["honorPoints"] as? Int,
              let statusRaw = data["status"] as? String,
              let status = PlayerStatus(rawValue: statusRaw) else {
            throw RealtimeDatabaseError.decodingFailed
        }

        var factionCard: FactionCard?
        if let factionData = data["factionCard"] as? [String: Any],
           let factionRaw = factionData["faction"] as? String,
           let faction = Faction(rawValue: factionRaw),
           let number = factionData["number"] as? Int {
            factionCard = FactionCard(faction: faction, number: number)
        }

        var hand: [NinjaCard] = []
        if let handData = data["hand"] as? [[String: Any]] {
            for cardData in handData {
                if let typeRaw = cardData["type"] as? String,
                   let type = NinjaCardType(rawValue: typeRaw),
                   let number = cardData["number"] as? Int {
                    hand.append(NinjaCard(type: type, number: number))
                }
            }
        }

        let lastSeen: Date
        if let lastSeenTimestamp = data["lastSeen"] as? Double {
            lastSeen = Date(timeIntervalSince1970: lastSeenTimestamp)
        } else {
            lastSeen = Date()
        }

        return Player(
            id: id,
            userId: userId,
            displayName: displayName,
            isHost: isHost,
            isReady: isReady,
            factionCard: factionCard,
            hand: hand,
            isAlive: isAlive,
            honorPoints: honorPoints,
            status: status,
            lastSeen: lastSeen
        )
    }

    nonisolated private func decodeAction(from data: [String: Any]) throws -> PlayerAction {
        guard let idString = data["id"] as? String,
              let id = UUID(uuidString: idString),
              let playerId = data["playerId"] as? String,
              let cardTypeRaw = data["cardType"] as? String,
              let cardType = NinjaCardType(rawValue: cardTypeRaw),
              let subPhaseRaw = data["subPhase"] as? Int,
              let subPhase = ActionSubPhase(rawValue: subPhaseRaw),
              let timestamp = data["timestamp"] as? Double else {
            throw RealtimeDatabaseError.decodingFailed
        }

        return PlayerAction(
            id: id,
            playerId: playerId,
            cardType: cardType,
            targetId: data["targetId"] as? String,
            secondTargetId: data["secondTargetId"] as? String,
            subPhase: subPhase,
            timestamp: Date(timeIntervalSince1970: timestamp),
            tricksterNumber: data["tricksterNumber"] as? Int
        )
    }

    nonisolated private func decodeDraftSelection(from data: [String: Any], playerId: String) throws -> DraftSelection {
        guard let round = data["round"] as? Int,
              let selectedCardIndex = data["selectedCardIndex"] as? Int,
              let keptCardData = data["keptCard"] as? [String: Any],
              let keptTypeRaw = keptCardData["type"] as? String,
              let keptType = NinjaCardType(rawValue: keptTypeRaw),
              let keptNumber = keptCardData["number"] as? Int,
              let timestamp = data["timestamp"] as? Double else {
            throw RealtimeDatabaseError.decodingFailed
        }

        let keptCard = NinjaCard(type: keptType, number: keptNumber)

        var cardsToPass: [NinjaCard] = []
        if let cardsData = data["cardsToPass"] as? [[String: Any]] {
            for cardData in cardsData {
                if let typeRaw = cardData["type"] as? String,
                   let type = NinjaCardType(rawValue: typeRaw),
                   let number = cardData["number"] as? Int {
                    cardsToPass.append(NinjaCard(type: type, number: number))
                }
            }
        }

        return DraftSelection(
            playerId: playerId,
            round: round,
            selectedCardIndex: selectedCardIndex,
            keptCard: keptCard,
            cardsToPass: cardsToPass,
            timestamp: Date(timeIntervalSince1970: timestamp)
        )
    }
    
}
