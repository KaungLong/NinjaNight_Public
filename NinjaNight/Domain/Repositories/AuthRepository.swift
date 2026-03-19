//
//  AuthRepository.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - AuthRepository Protocol

/// 認證 Repository 協議
/// 定義所有認證相關的資料操作
protocol AuthRepository: CurrentUserProvider, Sendable {
    
    /// 使用 Apple ID 登入
    /// - Parameter credential: Apple ID 認證資訊
    /// - Returns: 登入的用戶
    func signInWithApple(credential: AppleIDCredential) async throws -> User

    /// 使用 Google 帳號登入
    /// - Parameter credential: Google 認證資訊
    /// - Returns: 登入的用戶
    func signInWithGoogle(credential: GoogleIDCredential) async throws -> User
    
    /// 登出
    func signOut() async throws
    
    /// 取得當前登入用戶
    /// - Returns: 當前用戶，未登入則為 nil
    func getCurrentUser() async -> User?
    
    /// 監聽認證狀態變化
    /// - Returns: 認證狀態的 AsyncStream
    func observeAuthState() -> AsyncStream<User?>
    
    /// 更新用戶資料
    /// - Parameter user: 要更新的用戶資料
    func updateUser(_ user: User) async throws
    
    /// 刪除帳號
    func deleteAccount() async throws
}

// MARK: - AppleIDCredential

/// Apple ID 認證憑證
nonisolated struct AppleIDCredential: Sendable {
    let userIdentifier: String
    let fullName: PersonNameComponents?
    let email: String?
    let identityToken: Data?
    let authorizationCode: Data?
    let rawNonce: String?  // Firebase 所需的原始 nonce
    
    init(
        userIdentifier: String,
        fullName: PersonNameComponents? = nil,
        email: String? = nil,
        identityToken: Data? = nil,
        authorizationCode: Data? = nil,
        rawNonce: String? = nil
    ) {
        self.userIdentifier = userIdentifier
        self.fullName = fullName
        self.email = email
        self.identityToken = identityToken
        self.authorizationCode = authorizationCode
        self.rawNonce = rawNonce
    }
    
    /// 取得 identity token 的字串形式
    nonisolated var identityTokenString: String? {
        guard let tokenData = identityToken else { return nil }
        return String(data: tokenData, encoding: .utf8)
    }
}

// MARK: - GoogleIDCredential

/// Google 認證憑證
nonisolated struct GoogleIDCredential: Sendable {
    let userIdentifier: String
    let fullName: PersonNameComponents?
    let email: String?
    let idToken: String
    let accessToken: String

    init(
        userIdentifier: String,
        fullName: PersonNameComponents? = nil,
        email: String? = nil,
        idToken: String,
        accessToken: String
    ) {
        self.userIdentifier = userIdentifier
        self.fullName = fullName
        self.email = email
        self.idToken = idToken
        self.accessToken = accessToken
    }
}

// MARK: - AuthError

/// 認證錯誤
enum AuthError: Error, LocalizedError, Sendable {
    case signInFailed(String)
    case signOutFailed
    case notAuthenticated
    case invalidCredential
    case userNotFound
    case networkError
    case unknown(Error)
    
    var errorDescription: String? {
        switch self {
        case .signInFailed(let reason):
            return "登入失敗：\(reason)"
        case .signOutFailed:
            return "登出失敗"
        case .notAuthenticated:
            return "尚未登入"
        case .invalidCredential:
            return "無效的認證資訊"
        case .userNotFound:
            return "找不到用戶"
        case .networkError:
            return "網路連線錯誤"
        case .unknown(let error):
            return "未知錯誤：\(error.localizedDescription)"
        }
    }
}
