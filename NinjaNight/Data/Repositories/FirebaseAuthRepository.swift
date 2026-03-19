//
//  FirebaseAuthRepository.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - FirebaseAuthRepository

/// Firebase 認證 Repository 實作
/// 整合 Apple Sign In、Firebase Auth 和 Firestore User 服務
final class FirebaseAuthRepository: AuthRepository, @unchecked Sendable {
    
    // MARK: - Dependencies
    
    private let firebaseAuthService: FirebaseAuthService
    private let firestoreUserService: FirestoreUserService
    
    // MARK: - State
    
    private var currentUser: User?
    
    // MARK: - Initialization
    
    init(
        firebaseAuthService: FirebaseAuthService,
        firestoreUserService: FirestoreUserService
    ) {
        self.firebaseAuthService = firebaseAuthService
        self.firestoreUserService = firestoreUserService
        
        Logger.auth("FirebaseAuthRepository initialized")
    }
    
    // MARK: - AuthRepository
    
    func signInWithApple(credential: AppleIDCredential) async throws -> User {
        // 1. 使用 Firebase 登入
        let userId = try await firebaseAuthService.signIn(with: credential)
        
        // 2. 檢查用戶是否已存在
        if let existingUser = try await firestoreUserService.getUser(userId: userId) {
            // 更新最後登入時間（saveUser 會自動更新）
            try await firestoreUserService.saveUser(existingUser)
            currentUser = existingUser
            Logger.auth("Existing user signed in: \(existingUser.id)")
            return existingUser
        }
        
        // 3. 建立新用戶
        let displayName = buildDisplayName(from: credential)
        let newUser = User(
            id: userId,
            displayName: displayName,
            appleUserId: credential.userIdentifier,
            googleUserId: nil,
            email: credential.email,
            totalGames: 0,
            wins: 0,
            honorPoints: 0,
            createdAt: Date()
        )
        
        // 4. 儲存到 Firestore
        try await firestoreUserService.saveUser(newUser)
        currentUser = newUser
        
        Logger.auth("New user created and signed in: \(newUser.id)")
        return newUser
    }

    func signInWithGoogle(credential: GoogleIDCredential) async throws -> User {
        // 1. 使用 Firebase 登入
        let userId = try await firebaseAuthService.signIn(with: credential)

        // 2. 檢查用戶是否已存在
        if var existingUser = try await firestoreUserService.getUser(userId: userId) {
            if (existingUser.googleUserId ?? "").isEmpty {
                existingUser.googleUserId = credential.userIdentifier
            }
            if (existingUser.email ?? "").isEmpty {
                existingUser.email = credential.email
            }
            try await firestoreUserService.saveUser(existingUser)
            currentUser = existingUser
            Logger.auth("Existing Google user signed in: \(existingUser.id)")
            return existingUser
        }

        // 3. 建立新用戶
        let displayName = buildDisplayName(from: credential)
        let newUser = User(
            id: userId,
            displayName: displayName,
            appleUserId: nil,
            googleUserId: credential.userIdentifier,
            email: credential.email,
            totalGames: 0,
            wins: 0,
            honorPoints: 0,
            createdAt: Date()
        )

        // 4. 儲存到 Firestore
        try await firestoreUserService.saveUser(newUser)
        currentUser = newUser
        Logger.auth("New Google user created and signed in: \(newUser.id)")
        return newUser
    }
    
    func signOut() async throws {
        try firebaseAuthService.signOut()
        currentUser = nil
        Logger.auth("User signed out")
    }
    
    func getCurrentUser() async -> User? {
        // 優先返回快取的用戶
        if let user = currentUser {
            return user
        }
        
        // 從 Firebase 取得當前用戶 ID
        guard let userId = firebaseAuthService.getCurrentUserId() else {
            return nil
        }
        
        // 從 Firestore 取得用戶資料
        do {
            let user = try await firestoreUserService.getUser(userId: userId)
            currentUser = user
            return user
        } catch {
            Logger.error(error, message: "Failed to get user from Firestore", category: .auth)
            return nil
        }
    }
    
    func observeAuthState() -> AsyncStream<User?> {
        AsyncStream { [weak self] continuation in
            Task {
                let authStateStream = self?.firebaseAuthService.observeAuthState() ?? AsyncStream<String?> { emptyContinuation in
                    emptyContinuation.finish()
                }
                for await userId in authStateStream {
                    if let userId = userId {
                        // 從 Firestore 取得用戶資料
                        do {
                            let user = try await self?.firestoreUserService.getUser(userId: userId)
                            self?.currentUser = user
                            continuation.yield(user)
                        } catch {
                            Logger.error(error, message: "Failed to get user in auth state observer", category: .auth)
                            continuation.yield(nil)
                        }
                    } else {
                        self?.currentUser = nil
                        continuation.yield(nil)
                    }
                }
            }
        }
    }
    
    func updateUser(_ user: User) async throws {
        try await firestoreUserService.saveUser(user)
        currentUser = user
        Logger.auth("User updated: \(user.id)")
    }
    
    func deleteAccount() async throws {
        guard let userId = firebaseAuthService.getCurrentUserId() else {
            throw AuthError.notAuthenticated
        }
        
        // 1. 刪除 Firestore 用戶資料
        try await firestoreUserService.deleteUser(userId: userId)
        
        // 2. 登出（清除本地 Auth session）
        try firebaseAuthService.signOut()
        
        currentUser = nil
        Logger.auth("Account deleted and signed out: \(userId)")
    }
    
    // MARK: - Private Methods
    
    private func buildDisplayName(from credential: AppleIDCredential) -> String {
        let components = [
            credential.fullName?.givenName,
            credential.fullName?.familyName
        ].compactMap { $0 }
        
        let fullName = components.joined(separator: " ")
        
        if fullName.isEmpty {
            // 如果沒有名字，使用預設名稱
            return "Ninja\(Int.random(in: 1000...9999))"
        }

        return fullName
    }

    private func buildDisplayName(from credential: GoogleIDCredential) -> String {
        let components = [
            credential.fullName?.givenName,
            credential.fullName?.familyName
        ].compactMap { $0 }

        let fullName = components.joined(separator: " ")
        if !fullName.isEmpty {
            return fullName
        }

        if let email = credential.email, !email.isEmpty {
            return email.split(separator: "@").first.map(String.init) ?? "Ninja\(Int.random(in: 1000...9999))"
        }

        return "Ninja\(Int.random(in: 1000...9999))"
    }
}
