//
//  SignInWithAppleUseCase.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - SignInWithAppleUseCase

/// Sign in with Apple 使用案例
final class SignInWithAppleUseCase: Sendable {
    
    // MARK: - Dependencies
    
    private let authRepository: AuthRepository
    
    // MARK: - Initialization
    
    init(authRepository: AuthRepository) {
        self.authRepository = authRepository
    }
    
    // MARK: - Execute
    
    /// 執行 Apple 登入
    func execute(credential: AppleIDCredential) async throws -> User {
        try await authRepository.signInWithApple(credential: credential)
    }
}
