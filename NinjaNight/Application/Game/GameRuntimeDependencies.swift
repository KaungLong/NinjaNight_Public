//
//  GameRuntimeDependencies.swift
//  NinjaNight
//

import Foundation

// MARK: - GameRuntimeDependencies

/// 遊戲執行期依賴集合。
/// 由 Application 層負責組裝，避免 ViewModel 直接 new 協調器/handler。
@MainActor
struct GameRuntimeDependencies {
    let tokenAwardHandler: HonorTokenAwardHandler
    let gameStateHandler: GameStateHandler
    let cardActionHandler: CardActionHandler
    let submissionHandler: SubmissionHandler
    let actionExecutionManager: ActionExecutionManager
    let phaseTransitionCoordinator: PhaseTransitionCoordinator
    let interactionHandler: InteractionHandler
    let summaryLogger: GameSummaryLogger
    let hostControlObserver: HostControlObserver
    let submissionService: GameSubmissionService
    let tokenRefreshService: HonorTokenRefreshService
    let mockPlayerCoordinator: MockPlayerCoordinator
    let hostPhaseCoordinator: HostPhaseCoordinator
    let presenceCoordinator: PresenceCoordinator
}
