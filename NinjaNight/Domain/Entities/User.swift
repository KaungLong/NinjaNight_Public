//
//  User.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - User

/// 用戶實體
/// 儲存在 Firestore /users/{userId}
nonisolated struct User: Identifiable, Codable, Sendable, Equatable {
    let id: String
    var displayName: String
    var avatarEmoji: String?
    var appleUserId: String?
    var googleUserId: String?
    var email: String?
    var totalGames: Int
    var wins: Int
    var honorPoints: Int
    var createdAt: Date
    var lastLoginAt: Date
    
    // MARK: - Initialization
    
    init(
        id: String,
        displayName: String,
        avatarEmoji: String? = GameEmoji.ninja,
        appleUserId: String? = nil,
        googleUserId: String? = nil,
        email: String? = nil,
        totalGames: Int = 0,
        wins: Int = 0,
        honorPoints: Int = 0,
        createdAt: Date = Date(),
        lastLoginAt: Date = Date()
    ) {
        self.id = id
        self.displayName = displayName
        self.avatarEmoji = avatarEmoji
        self.appleUserId = appleUserId
        self.googleUserId = googleUserId
        self.email = email
        self.totalGames = totalGames
        self.wins = wins
        self.honorPoints = honorPoints
        self.createdAt = createdAt
        self.lastLoginAt = lastLoginAt
    }
}

// MARK: - User Extensions

nonisolated extension User {
    /// 勝率
    var winRate: Double {
        guard totalGames > 0 else { return 0 }
        return Double(wins) / Double(totalGames)
    }
    
    /// 格式化勝率字串
    var winRateFormatted: String {
        String(format: "%.1f%%", winRate * 100)
    }
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension User {
    static func mock(
        id: String = UUID().uuidString,
        displayName: String = "TestPlayer"
    ) -> User {
        User(
            id: id,
            displayName: displayName,
            avatarEmoji: GameEmoji.ninja,
            appleUserId: "apple_\(id)",
            googleUserId: "google_\(id)",
            email: "test@example.com",
            totalGames: 10,
            wins: 5,
            honorPoints: 100
        )
    }
}
#endif
