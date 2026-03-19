//
//  CurrentUserProvider.swift
//  NinjaNight
//

import Foundation

// MARK: - CurrentUserProvider

protocol CurrentUserProvider: Sendable {
    func getCurrentUser() async -> User?
}
