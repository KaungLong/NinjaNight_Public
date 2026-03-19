//
//  SignInWithAppleUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - SignInWithAppleUseCase

final class SignInWithAppleUseCase: Sendable {

    private let authRepository: AuthRepository

    init(authRepository: AuthRepository) {
        self.authRepository = authRepository
    }

    func execute(credential: AppleIDCredential) async throws -> User {
        try await authRepository.signInWithApple(credential: credential)
    }
}
