//
//  SignInWithGoogleUseCase.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/2/24.
//

import Foundation

// MARK: - SignInWithGoogleUseCase

/// Sign in with Google 使用案例
final class SignInWithGoogleUseCase: Sendable {

    // MARK: - Dependencies

    private let authRepository: AuthRepository

    // MARK: - Initialization

    init(authRepository: AuthRepository) {
        self.authRepository = authRepository
    }

    // MARK: - Execute

    /// 執行 Google 登入
    func execute(credential: GoogleIDCredential) async throws -> User {
        try await authRepository.signInWithGoogle(credential: credential)
    }
}
