//
//  FirebaseGameLogService.swift
//  NinjaNight
//
//  Created by Claude on 2026/02/10.
//  Firebase 遊戲日誌同步服務（與 UI 層的 GameLogService 區分）
//

import Foundation
@preconcurrency import FirebaseDatabase

// MARK: - Protocol

protocol FirebaseGameLogServiceProtocol {
    /// 更新 Host 權限（Host 轉移時動態切換）
    func updateHostMode(_ isHost: Bool)

    /// 新增單一遊戲日誌到 Firebase
    /// - Parameters:
    ///   - entry: 日誌條目
    ///   - currentRound: 當前輪次（可選，如果 entry 未設置）
    func appendLog(_ entry: GameLogEntry, currentRound: Int?) async throws

    /// 批次新增遊戲日誌到 Firebase
    func appendLogs(_ entries: [GameLogEntry], currentRound: Int?) async throws

    /// 從 Firebase 讀取所有遊戲日誌
    func getAllLogs() async throws -> [GameLogEntry]
}

// MARK: - Implementation

@MainActor
final class FirebaseGameLogService: FirebaseGameLogServiceProtocol {

    // MARK: - Properties

    private let database: DatabaseReference
    private let gameId: String
    private var isHost: Bool

    // MARK: - Initialization

    init(database: DatabaseReference, gameId: String, isHost: Bool) {
        self.database = database
        self.gameId = gameId
        self.isHost = isHost
    }

    func updateHostMode(_ isHost: Bool) {
        self.isHost = isHost
    }

    // MARK: - Public Methods

    func appendLog(_ entry: GameLogEntry, currentRound: Int?) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }

        // 自動填入當前輪次
        var modifiedEntry = entry
        if let round = currentRound {
            modifiedEntry.round = round
        } else {
            Logger.warning("⚠️ Warning: appendLog called with no currentRound, defaulting round to \(entry.round)")
        }

        // 確保 timestamp 是新的
        if modifiedEntry.timestamp.timeIntervalSinceNow < -1.0 {
            // 如果是舊的時間戳，可能需要更新？
            // 通常由 Handler 創建時已經是新的，這裡保持原樣
        }

        let data = try encodeToDict(modifiedEntry)
        try await database.child(FirebasePaths.log(gameId, modifiedEntry.id.uuidString)).setValue(data)
    }

    func appendLogs(_ entries: [GameLogEntry], currentRound: Int?) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }

        for entry in entries {
            try await appendLog(entry, currentRound: currentRound)
        }
    }

    func getAllLogs() async throws -> [GameLogEntry] {
        let logsPath = FirebasePaths.logs(gameId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: logsPath)

        guard let data = snapshot.value as? [String: [String: Any]] else {
            return []
        }

        var entries: [GameLogEntry] = []
        for (_, logData) in data {
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: logData)
                let entry = try JSONDecoder().decode(GameLogEntry.self, from: jsonData)
                entries.append(entry)
            } catch {
                Logger.error("❌ Failed to decode log: \(error)")
            }
        }

        // 按時間排序
        return entries.sorted { $0.timestamp < $1.timestamp }
    }

    // MARK: - Private Helpers

    private func encodeToDict<T: Encodable>(_ value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GameSyncError.encodingFailed
        }
        return dict
    }
}
