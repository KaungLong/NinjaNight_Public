//
//  FirestoreUserService.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation
import FirebaseFirestore

// MARK: - FirestoreUserService

/// Firestore 用戶資料服務
/// 處理用戶資料的 CRUD 操作
final class FirestoreUserService: Sendable {
    
    // MARK: - Properties
    
    private let db = Firestore.firestore()
    private let collection = "users"
    
    // MARK: - Initialization
    
    init() {
        Logger.info("FirestoreUserService initialized")
    }
    
    // MARK: - Create / Update
    
    /// 建立或更新用戶資料
    /// - Parameter user: 用戶資料
    func saveUser(_ user: User) async throws {
        let data: [String: Any] = [
            "id": user.id,
            "displayName": user.displayName,
            "avatarEmoji": user.avatarEmoji ?? "🥷",
            "appleUserId": user.appleUserId ?? "",
            "googleUserId": user.googleUserId ?? "",
            "email": user.email ?? "",
            "totalGames": user.totalGames,
            "wins": user.wins,
            "honorPoints": user.honorPoints,
            "createdAt": user.createdAt,
            "lastLoginAt": FieldValue.serverTimestamp()
        ]
        
        try await db.collection(collection).document(user.id).setData(data, merge: true)
        Logger.database("User saved: \(user.id)")
    }
    
    // MARK: - Read
    
    /// 取得用戶資料
    /// - Parameter userId: 用戶 ID
    /// - Returns: 用戶資料，不存在則為 nil
    func getUser(userId: String) async throws -> User? {
        let document = try await db.collection(collection).document(userId).getDocument()
        
        guard document.exists, let data = document.data() else {
            Logger.database("User not found: \(userId)")
            return nil
        }
        
        return parseUser(from: data)
    }
    
    /// 檢查用戶是否存在
    /// - Parameter userId: 用戶 ID
    /// - Returns: 是否存在
    func userExists(userId: String) async throws -> Bool {
        let document = try await db.collection(collection).document(userId).getDocument()
        return document.exists
    }
    
    // MARK: - Update
    
    /// 更新用戶顯示名稱
    /// - Parameters:
    ///   - userId: 用戶 ID
    ///   - displayName: 新的顯示名稱
    func updateDisplayName(userId: String, displayName: String) async throws {
        try await db.collection(collection).document(userId).updateData([
            "displayName": displayName
        ])
        Logger.database("User display name updated: \(userId)")
    }
    
    /// 更新遊戲統計
    /// - Parameters:
    ///   - userId: 用戶 ID
    ///   - won: 是否獲勝
    ///   - honorPoints: 獲得的榮譽點數
    func updateGameStats(userId: String, won: Bool, honorPoints: Int) async throws {
        var updates: [String: Any] = [
            "totalGames": FieldValue.increment(Int64(1)),
            "honorPoints": FieldValue.increment(Int64(honorPoints))
        ]
        
        if won {
            updates["wins"] = FieldValue.increment(Int64(1))
        }
        
        try await db.collection(collection).document(userId).updateData(updates)
        Logger.database("User game stats updated: \(userId)")
    }
    
    // MARK: - Delete
    
    /// 刪除用戶資料
    /// - Parameter userId: 用戶 ID
    func deleteUser(userId: String) async throws {
        try await db.collection(collection).document(userId).delete()
        Logger.database("User deleted: \(userId)")
    }
    
    // MARK: - Private Methods
    
    private func parseUser(from data: [String: Any]) -> User? {
        guard let id = data["id"] as? String else {
            return nil
        }
        
        let displayName = data["displayName"] as? String ?? "Ninja"
        let avatarEmoji = data["avatarEmoji"] as? String
        let appleUserIdRaw = data["appleUserId"] as? String
        let googleUserIdRaw = data["googleUserId"] as? String
        let emailRaw = data["email"] as? String
        let appleUserId = (appleUserIdRaw?.isEmpty == false) ? appleUserIdRaw : nil
        let googleUserId = (googleUserIdRaw?.isEmpty == false) ? googleUserIdRaw : nil
        let email = (emailRaw?.isEmpty == false) ? emailRaw : nil
        let totalGames = data["totalGames"] as? Int ?? 0
        let wins = data["wins"] as? Int ?? 0
        let honorPoints = data["honorPoints"] as? Int ?? 0
        
        let createdAt: Date
        if let timestamp = data["createdAt"] as? Timestamp {
            createdAt = timestamp.dateValue()
        } else {
            createdAt = Date()
        }
        
        return User(
            id: id,
            displayName: displayName,
            avatarEmoji: avatarEmoji,
            appleUserId: appleUserId,
            googleUserId: googleUserId,
            email: email,
            totalGames: totalGames,
            wins: wins,
            honorPoints: honorPoints,
            createdAt: createdAt
        )
    }
}
