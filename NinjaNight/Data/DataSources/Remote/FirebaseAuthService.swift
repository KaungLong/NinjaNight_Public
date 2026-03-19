//
//  FirebaseAuthService.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

@preconcurrency import Foundation
@preconcurrency import FirebaseAuth

// MARK: - FirebaseAuthService

/// Firebase 認證服務
/// 處理 Firebase Authentication 相關操作
nonisolated final class FirebaseAuthService: @unchecked Sendable {
    
    // MARK: - Properties
    
    private var authStateHandle: AuthStateDidChangeListenerHandle?
    
    // MARK: - Initialization
    
    init() {
        Logger.info("FirebaseAuthService initialized")
    }
    
    deinit {
        if let handle = authStateHandle {
            Auth.auth().removeStateDidChangeListener(handle)
        }
    }
    
    // MARK: - Sign In
    
    /// 使用 Apple ID 憑證登入 Firebase
    /// - Parameter credential: Apple ID 認證資訊（包含 identity token 和 nonce）
    /// - Returns: Firebase 用戶 ID
    func signIn(with credential: AppleIDCredential) async throws -> String {
        guard let identityTokenString = credential.identityTokenString else {
            throw AuthError.invalidCredential
        }
        
        guard let rawNonce = credential.rawNonce else {
            throw AuthError.signInFailed("Missing nonce for Firebase authentication")
        }
        
        // 建立 Firebase OAuth credential
        let oauthCredential = OAuthProvider.appleCredential(
            withIDToken: identityTokenString,
            rawNonce: rawNonce,
            fullName: credential.fullName
        )
        
        // 使用 credential 登入 Firebase
        let result = try await Auth.auth().signIn(with: oauthCredential)
        
        Logger.auth("Firebase sign in successful: \(result.user.uid)")
        return result.user.uid
    }

    /// 使用 Google 憑證登入 Firebase
    /// - Parameter credential: Google 認證資訊（id token + access token）
    /// - Returns: Firebase 用戶 ID
    func signIn(with credential: GoogleIDCredential) async throws -> String {
        let oauthCredential = GoogleAuthProvider.credential(
            withIDToken: credential.idToken,
            accessToken: credential.accessToken
        )

        let result = try await Auth.auth().signIn(with: oauthCredential)
        Logger.auth("Firebase Google sign in successful: \(result.user.uid)")
        return result.user.uid
    }
    
    // MARK: - Sign Out
    
    /// 登出 Firebase
    func signOut() throws {
        try Auth.auth().signOut()
        Logger.auth("Firebase sign out successful")
    }
    
    // MARK: - Current User
    
    /// 取得當前登入的用戶 ID
    func getCurrentUserId() -> String? {
        return Auth.auth().currentUser?.uid
    }
    
    /// 取得當前 Firebase User
    func getCurrentFirebaseUser() -> FirebaseAuth.User? {
        return Auth.auth().currentUser
    }
    
    // MARK: - Auth State
    
    /// 監聽認證狀態變化
    func observeAuthState() -> AsyncStream<String?> {
        AsyncStream { continuation in
            let handle = Auth.auth().addStateDidChangeListener { _, user in
                continuation.yield(user?.uid)
                Logger.auth("Auth state changed: \(user?.uid ?? "nil")")
            }
            
            continuation.onTermination = { @Sendable _ in
                Auth.auth().removeStateDidChangeListener(handle)
            }
        }
    }
    
    // MARK: - Delete Account
    
    /// 刪除帳號
    func deleteAccount() async throws {
        guard let user = Auth.auth().currentUser else {
            throw AuthError.notAuthenticated
        }
        
        try await user.delete()
        Logger.auth("Firebase account deleted")
    }
    
    // MARK: - Re-authenticate
    
    /// 重新認證（用於敏感操作前）
    func reauthenticate(with credential: AppleIDCredential) async throws {
        guard let user = Auth.auth().currentUser else {
            throw AuthError.notAuthenticated
        }
        
        guard let identityTokenString = credential.identityTokenString,
              let rawNonce = credential.rawNonce else {
            throw AuthError.invalidCredential
        }
        
        let oauthCredential = OAuthProvider.appleCredential(
            withIDToken: identityTokenString,
            rawNonce: rawNonce,
            fullName: credential.fullName
        )
        
        try await user.reauthenticate(with: oauthCredential)
        Logger.auth("Firebase re-authentication successful")
    }

    /// 使用 Google 憑證重新認證（用於敏感操作前）
    func reauthenticate(with credential: GoogleIDCredential) async throws {
        guard let user = Auth.auth().currentUser else {
            throw AuthError.notAuthenticated
        }

        let oauthCredential = GoogleAuthProvider.credential(
            withIDToken: credential.idToken,
            accessToken: credential.accessToken
        )

        try await user.reauthenticate(with: oauthCredential)
        Logger.auth("Firebase Google re-authentication successful")
    }
}
