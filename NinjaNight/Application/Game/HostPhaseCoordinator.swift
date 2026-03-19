//
//  HostPhaseCoordinator.swift
//  NinjaNight
//
//  集中管理 Host 的「階段啟動」責任：
//  - phase handlers 字典
//  - executingPhases dedup guard
//  - auto-advance 觸發
//  - .finished 階段 Firestore room status 更新
//

import Foundation

@MainActor
final class HostPhaseCoordinator {

    private let roomRepository: RoomRepository

    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }

    // MARK: - Phase Handlers

    private let phaseHandlers: [GamePhase: any GamePhaseProtocol] = {
        var handlers: [GamePhase: any GamePhaseProtocol] = [:]
        handlers[.roundIntro] = RoundIntroPhaseHandler()
        handlers[.factionReveal] = FactionRevealPhaseHandler()
        handlers[.drafting] = DraftingPhaseHandler()
        handlers[.reveal] = RevealPhaseHandler()
        handlers[.scoring] = ScoringPhaseHandler()
        // action 階段由 subPhaseHandlers 處理
        return handlers
    }()

    private let subPhaseHandlers: [ActionSubPhase: ActionSubPhaseHandler] = {
        var handlers: [ActionSubPhase: ActionSubPhaseHandler] = [:]
        handlers[.spy] = SpyPhaseHandler()
        handlers[.hermit] = HermitPhaseHandler()
        handlers[.trickster] = TricksterPhaseHandler()
        handlers[.blindAssassin] = AssassinPhaseHandler()
        handlers[.jonin] = JoninPhaseHandler()
        return handlers
    }()

    // MARK: - State

    private(set) var executingPhases: Set<GamePhase> = []

    // MARK: - Handler Lookup

    func handler(for phase: GamePhase, subPhase: ActionSubPhase?) -> (any GamePhaseProtocol)? {
        if phase == .action, let subPhase = subPhase {
            return subPhaseHandlers[subPhase]
        }
        return phaseHandlers[phase]
    }

    func subPhaseHandler(for subPhase: ActionSubPhase) -> ActionSubPhaseHandler? {
        return subPhaseHandlers[subPhase]
    }

    // MARK: - Host Phase Start

    func handlePhaseStarted(
        phase: GamePhase,
        context: PhaseContext,
        roundParticipantPlayers: [Player],
        onAutoAdvance: @escaping () async -> Void,
        onMockAutoSubmit: @escaping (any GamePhaseProtocol, PhaseContext) async -> Void
    ) {
        guard let handler = phaseHandlers[phase] else { return }
        guard !executingPhases.contains(phase) else {
            Logger.game("⚠️ Skipping duplicate onPhaseStart for \(phase) - already executing")
            return
        }

        executingPhases.insert(phase)

        Task { @MainActor in
            defer {
                self.executingPhases.remove(phase)
            }
            do {
                try await handler.onPhaseStart(context: context)
                Logger.gameImportant("✅ Phase \(phase) onPhaseStart completed")
                await onMockAutoSubmit(handler, context)
            } catch {
                Logger.error("❌ Phase \(phase) onPhaseStart failed: \(error)")
            }
        }

        // 自動推進：新階段不需要任何人行動時立即進入下一階段
        let requiredPlayers = handler.getRequiredPlayers(allPlayers: roundParticipantPlayers)
        if requiredPlayers.isEmpty && phase != .roundIntro {
            Logger.gameImportant("📍 Phase \(phase) requires no player action, auto-advancing...")
            Task {
                let delay = AppConfigStore.shared.phaseAutoAdvanceDelay
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                await onAutoAdvance()
            }
        }
    }

    // MARK: - Finished

    func handleFinished(gameId: String) async {
        do {
            try await roomRepository.updateRoomStatus(roomId: gameId, status: .finished)
            Logger.gameImportant("✅ Room status updated to finished in Firestore")
        } catch {
            Logger.error("❌ Failed to update room status to finished: \(error)")
        }
    }

    // MARK: - Spy Effect

    /// 處理密探目標選擇（Host 執行）
    func executeSpyEffect(
        targetId: String,
        syncService: any GameSessionGateway,
        round: Int,
        players: [Player]
    ) async {
        do {
            let targetFaction = try await syncService.getPlayerFaction(targetId)
            let targetName = players.first { $0.id == targetId }?.displayName ?? "Unknown"

            var state = SyncGameState.action(subPhase: .spy, round: round)
            state.revealedInfo = RevealedInfo(
                targetId: targetId,
                targetName: targetName,
                faction: .init(type: targetFaction.type, number: targetFaction.number)
            )

            try await syncService.updateState(state)
            Logger.gameImportant("👁️ Spy revealed: \(targetName) = \(targetFaction.displayName)")
        } catch {
            Logger.error("❌ Failed to execute spy effect: \(error)")
        }
    }
}
