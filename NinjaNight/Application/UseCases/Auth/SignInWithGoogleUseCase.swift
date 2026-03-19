//
//  SignInWithGoogleUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - SignInWithGoogleUseCase

final class SignInWithGoogleUseCase: Sendable {

    private let authRepository: AuthRepository

    init(authRepository: AuthRepository) {
        self.authRepository = authRepository
    }

    func execute(credential: GoogleIDCredential) async throws -> User {
        try await authRepository.signInWithGoogle(credential: credential)
    }
}
