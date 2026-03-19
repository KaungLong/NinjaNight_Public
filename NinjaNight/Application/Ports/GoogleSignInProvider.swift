//
//  GoogleSignInProvider.swift
//  NinjaNight
//

import Foundation

// MARK: - GoogleSignInProvider

@MainActor
protocol GoogleSignInProvider: AnyObject {
    func signIn() async throws -> GoogleIDCredential
}
