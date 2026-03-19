//
//  AppleSignInService.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation
import AuthenticationServices

// MARK: - AppleSignInService

/// Apple Sign In 服務
/// 處理 Apple ID 登入流程
final class AppleSignInService: NSObject, Sendable, AppleSignInProvider {
    
    // MARK: - Public Methods
    
    /// 執行 Apple Sign In
    /// 會自動生成並管理 nonce
    func signIn() async throws -> AppleIDCredential {
        try await withCheckedThrowingContinuation { continuation in
            performSignIn(continuation: continuation)
        }
    }
    
    // MARK: - Private Methods
    
    @MainActor
    private func performSignIn(continuation: CheckedContinuation<AppleIDCredential, Error>) {
        // 生成 nonce
        let hashedNonce = NonceManager.shared.generateNonce()
        
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = hashedNonce  // 傳送 hashed nonce 給 Apple
        
        let controller = ASAuthorizationController(authorizationRequests: [request])
        
        let delegate = AppleSignInDelegate(continuation: continuation)
        controller.delegate = delegate
        controller.presentationContextProvider = delegate
        
        // 保持 delegate 的引用
        objc_setAssociatedObject(
            controller,
            "delegate",
            delegate,
            .OBJC_ASSOCIATION_RETAIN_NONATOMIC
        )
        
        controller.performRequests()
    }
}

// MARK: - AppleSignInDelegate

private class AppleSignInDelegate: NSObject,
    ASAuthorizationControllerDelegate,
    ASAuthorizationControllerPresentationContextProviding {
    
    private var continuation: CheckedContinuation<AppleIDCredential, Error>?
    
    init(continuation: CheckedContinuation<AppleIDCredential, Error>) {
        self.continuation = continuation
    }
    
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        // 獲取當前 window
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else {
            return UIWindow()
        }
        return window
    }
    
    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        guard let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            continuation?.resume(throwing: AuthError.invalidCredential)
            continuation = nil
            NonceManager.shared.clearNonce()
            return
        }
        
        // 取得 raw nonce
        let rawNonce = NonceManager.shared.getCurrentNonce()
        NonceManager.shared.clearNonce()
        
        let credential = AppleIDCredential(
            userIdentifier: appleIDCredential.user,
            fullName: appleIDCredential.fullName,
            email: appleIDCredential.email,
            identityToken: appleIDCredential.identityToken,
            authorizationCode: appleIDCredential.authorizationCode,
            rawNonce: rawNonce
        )
        
        continuation?.resume(returning: credential)
        continuation = nil
        
        Logger.auth("Apple Sign In completed successfully")
    }
    
    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithError error: Error
    ) {
        NonceManager.shared.clearNonce()
        Logger.error(error, message: "Apple Sign In failed", category: .auth)
        continuation?.resume(throwing: AuthError.signInFailed(error.localizedDescription))
        continuation = nil
    }
}
