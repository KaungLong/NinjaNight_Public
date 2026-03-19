//
//  GameViewModel+Delegates.swift
//  NinjaNight
//
//  GameViewModel 的 Handler delegate 協議實作
//

import Foundation

// MARK: - CardActionHandlerDelegate

extension GameViewModel: CardActionHandlerDelegate {
    func cardActionHandler(_ handler: CardActionHandler, didCompleteWithError error: Error?) {
        if let error = error {
            self.errorMessage = error.localizedDescription
        }
    }

    func cardActionHandler(_ handler: CardActionHandler, didSelectCards indices: Set<Int>) {
        self.selectedCardIndices = indices
    }

    func cardActionHandler(_ handler: CardActionHandler, didSelectTargets targetIds: [String]) {
        self.selectedTargetIds = Set(targetIds)
    }
}

// MARK: - SubmissionHandlerDelegate

extension GameViewModel: SubmissionHandlerDelegate {
    func submissionHandler(_ handler: SubmissionHandler, didCompleteWithError error: Error?) {
        if let error = error {
            self.errorMessage = error.localizedDescription
            Logger.error("❌ [SubmissionHandler] Error: \(error)")
        }
    }

    func submissionHandler(_ handler: SubmissionHandler, didUpdateProgress progress: GameProgress) {
        Logger.game("📊 [SubmissionHandler] Progress updated: \(progress.completed.count)/\(progress.required.count)")
    }
}

// MARK: - ActionExecutionManagerDelegate

extension GameViewModel: ActionExecutionManagerDelegate {
    func executionManager(_ manager: ActionExecutionManager, didCompleteWithError error: Error?) {
        if let error = error {
            self.errorMessage = error.localizedDescription
            Logger.error("❌ [ActionExecutionManager] Error: \(error)")
        }
    }

    func executionManager(_ manager: ActionExecutionManager, didAdvanceToSubPhase subPhase: ActionSubPhase?) {
        Logger.game("📊 [ActionExecutionManager] Advanced to subPhase: \(String(describing: subPhase))")
    }
}

// MARK: - PhaseTransitionCoordinatorDelegate

extension GameViewModel: PhaseTransitionCoordinatorDelegate {
    func transitionCoordinator(_ coordinator: PhaseTransitionCoordinator, didCompleteWithError error: Error?) {
        if let error = error {
            self.errorMessage = error.localizedDescription
            Logger.error("❌ [PhaseTransitionCoordinator] Error: \(error)")
        }
    }
}

// MARK: - InteractionHandlerDelegate

extension GameViewModel: InteractionHandlerDelegate {
    func interactionHandler(_ handler: InteractionHandler, didCompleteWithError error: Error?) {
        if let error = error {
            self.errorMessage = error.localizedDescription
            Logger.error("❌ [InteractionHandler] Error: \(error)")
        }
    }

    func interactionHandler(_ handler: InteractionHandler, didReceiveInteraction interaction: PendingInteraction) {
        Logger.game("🔔 [InteractionHandler] Received interaction: \(interaction.type)")
    }

    func interactionHandler(_ handler: InteractionHandler, didClearInteraction type: InteractionType) {
        Logger.game("✅ [InteractionHandler] Cleared interaction: \(type)")
    }

    func interactionHandler(_ handler: InteractionHandler, didUpdateTargetHonorTokens tokens: [HonorToken]) {
        targetHonorTokens = tokens
    }
}

// MARK: - MockPlayerCoordinatorDelegate

extension GameViewModel: MockPlayerCoordinatorDelegate {
    func mockPlayerCoordinator(_ coordinator: MockPlayerCoordinator, handleCounterCardForPlayer playerId: String, interaction: PendingInteraction) async throws {
        try await submissionHandler.handleCounterCardConfirmation(playerId: playerId, interaction: interaction)
    }

    func mockPlayerCoordinator(_ coordinator: MockPlayerCoordinator, handleReflectorForAttacker attackerId: String) async throws {
        try await submissionHandler.handleReflectorConfirmation(attackerId: attackerId)
    }
}
