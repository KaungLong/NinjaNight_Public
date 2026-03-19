//
//  AppleSignInProvider.swift
//  NinjaNight
//

import Foundation

// MARK: - AppleSignInProvider

protocol AppleSignInProvider: Sendable {
    func signIn() async throws -> AppleIDCredential
}
