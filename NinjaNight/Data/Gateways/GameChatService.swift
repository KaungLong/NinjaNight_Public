//
//  GameChatService.swift
//  NinjaNight
//
//  遊戲聊天室即時同步服務（Realtime Database）
//

import Foundation
@preconcurrency import FirebaseDatabase

final class GameChatService: @unchecked Sendable {
    private let database: Database

    init(databaseURL: String = Constants.Firebase.realtimeDatabaseURL) {
        self.database = Database.database(url: databaseURL)
    }

    func observeMessages(gameId: String, limit: UInt = 150) -> AsyncStream<GameChatMessage> {
        AsyncStream { continuation in
            let path = FirebasePaths.chatMessages(gameId)
            let query = RealtimeDatabaseAccessor.reference(at: path)
                .queryOrdered(byChild: "timestamp")
                .queryLimited(toLast: limit)

            let handle = query.observe(.childAdded) { snapshot in
                guard let message = Self.decodeMessage(snapshot: snapshot) else { return }
                continuation.yield(message)
            }

            continuation.onTermination = { _ in
                RealtimeDatabaseAccessor.reference(at: path)
                    .queryOrdered(byChild: "timestamp")
                    .queryLimited(toLast: limit)
                    .removeObserver(withHandle: handle)
            }
        }
    }

    func sendMessage(
        gameId: String,
        senderId: String,
        senderName: String,
        content: String
    ) async throws {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let payload: [String: Any] = [
            "senderId": senderId,
            "senderName": senderName,
            "content": trimmed,
            "timestamp": ServerValue.timestamp()
        ]

        let ref = database.reference(withPath: FirebasePaths.chatMessages(gameId)).childByAutoId()
        try await ref.setValue(payload)
    }

    private static func decodeMessage(snapshot: DataSnapshot) -> GameChatMessage? {
        guard let raw = snapshot.value as? [String: Any],
              let senderId = raw["senderId"] as? String,
              let senderName = raw["senderName"] as? String,
              let content = raw["content"] as? String else {
            return nil
        }

        let timestampMs = parseTimestamp(raw["timestamp"])
        return GameChatMessage(
            id: snapshot.key,
            senderId: senderId,
            senderName: senderName,
            content: content,
            timestampMs: timestampMs
        )
    }

    private static func parseTimestamp(_ value: Any?) -> Int64 {
        if let number = value as? NSNumber {
            return number.int64Value
        }
        if let int = value as? Int {
            return Int64(int)
        }
        if let double = value as? Double {
            return Int64(double)
        }
        return Int64(Date().timeIntervalSince1970 * 1000)
    }
}
