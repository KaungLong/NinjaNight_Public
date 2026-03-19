//
//  GameViewModel+HandlerContext.swift
//  NinjaNight
//
//  GameViewModel 的 HandlerContext + PresenceCoordinatorContext 協議實作
//

import Foundation

// MARK: - HandlerContext Conformance

extension GameViewModel: HandlerContext {

    func getCurrentPhaseHandler() -> (any GamePhaseProtocol)? {
        return hostPhaseCoordinator.handler(for: phase, subPhase: subPhase)
    }

    func getSubPhaseHandler(for subPhase: ActionSubPhase) -> ActionSubPhaseHandler? {
        return hostPhaseCoordinator.subPhaseHandler(for: subPhase)
    }

    func getHandlerForCard(_ card: NinjaCard) -> ActionSubPhaseHandler? {
        guard let subPhase = card.type.actionSubPhase else { return nil }
        return hostPhaseCoordinator.subPhaseHandler(for: subPhase)
    }

    func makePhaseContext() -> PhaseContext {
        guard let syncService = syncService else {
            fatalError("SyncService must be initialized before creating PhaseContext")
        }
        return PhaseContext(
            syncService: syncService,
            allPlayers: players,
            roundParticipantIds: roundParticipantIds,
            round: round,
            subPhase: subPhase,
            roundIntroCountdown: AppConfigStore.shared.roundIntroCountdown
        )
    }

    func updateExecutionQueueEntry(
        matching execution: CurrentExecution,
        status: ExecutionQueueStatus?,
        targetIds: [String]?,
        targetNames: [String]?,
        note: String?
    ) async {
        guard isHost else { return }
        do {
            try await actionExecutionManager.updateQueueEntry(
                matching: execution,
                status: status,
                targetIds: targetIds,
                targetNames: targetNames,
                note: note
            )
        } catch {
            Logger.error("❌ [Queue] Failed to update execution queue entry: \(error)")
        }
    }
}

// MARK: - PresenceCoordinatorContext Conformance

extension GameViewModel: PresenceCoordinatorContext {
    func isAutomatedPlayer(_ id: String) -> Bool {
        mockPlayerCoordinator.isAutomatedPlayer(id)
    }
    func applyHostControl(_ state: HostControlState) {
        hostControlObserver.apply(state)
    }
}

// MARK: - GameSessionLifecycleContext Conformance

extension GameViewModel: GameSessionLifecycleContext {}
