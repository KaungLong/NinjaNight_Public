//
//  MockInteractionHandlerDelegate.swift
//  NinjaNightTests
//
//  InteractionHandlerDelegate 的測試用假實作
//

import Foundation
@testable import NinjaNight

@MainActor
final class MockInteractionHandlerDelegate: InteractionHandlerDelegate {

    // MARK: - Call Trackers

    var completedErrors: [Error?] = []
    var receivedInteractions: [PendingInteraction] = []
    var clearedInteractionTypes: [InteractionType] = []
    var updatedTargetHonorTokens: [[HonorToken]] = []

    // MARK: - Protocol

    func interactionHandler(_ handler: InteractionHandler, didCompleteWithError error: Error?) {
        completedErrors.append(error)
    }

    func interactionHandler(_ handler: InteractionHandler, didReceiveInteraction interaction: PendingInteraction) {
        receivedInteractions.append(interaction)
    }

    func interactionHandler(_ handler: InteractionHandler, didClearInteraction type: InteractionType) {
        clearedInteractionTypes.append(type)
    }

    func interactionHandler(_ handler: InteractionHandler, didUpdateTargetHonorTokens tokens: [HonorToken]) {
        updatedTargetHonorTokens.append(tokens)
    }

    // MARK: - Helpers

    var lastError: Error? { completedErrors.last.flatMap { $0 } }
    var didComplete: Bool { !completedErrors.isEmpty }
    var lastInteraction: PendingInteraction? { receivedInteractions.last }
}
