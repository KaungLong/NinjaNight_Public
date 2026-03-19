//
//  LoadCurrentUserUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - LoadCurrentUserUseCase

final class LoadCurrentUserUseCase: Sendable {

    private let currentUserProvider: CurrentUserProvider

    init(currentUserProvider: CurrentUserProvider) {
        self.currentUserProvider = currentUserProvider
    }

    func execute() async -> User? {
        await currentUserProvider.getCurrentUser()
    }
}
