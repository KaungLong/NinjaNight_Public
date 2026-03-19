//
//  MockHandlerContext.swift
//  NinjaNightTests
//
//  HandlerContext 的測試用假實作
//  供 SubmissionHandler / ActionExecutionManager 單元測試使用
//

import Foundation
@testable import NinjaNight

@MainActor
final class MockHandlerContext: HandlerContext {

    // MARK: - Protocol Properties

    var syncService: (any GameSessionGateway)?
    var gameId: String = "game_test"
    var playerId: String = "p1"
    var isHost: Bool = true
    var phase: GamePhase = .drafting
    var subPhase: ActionSubPhase? = nil
    var step: ActionStep? = nil
    var round: Int = 1
    var progress: GameProgress = GameProgress(required: [], completed: [])
    var players: [Player] = []
    var roundParticipantPlayers: [Player] = []
    var currentPlayer: Player? = nil
    var roundParticipationStates: [String: RoundParticipationState] = [:]
    var myHand: [NinjaCard] = []
    var selectedCardIndices: Set<Int> = []
    var playerHonorTokens: [String: Int] = [:]
    var canCurrentPlayerSubmit: Bool = true
    var currentExecution: CurrentExecution? = nil
    var pendingInteraction: PendingInteraction? = nil

    // MARK: - Stubbable Handler Accessors

    var stubbedCurrentPhaseHandler: (any GamePhaseProtocol)? = nil
    var stubbedSubPhaseHandler: ActionSubPhaseHandler? = nil

    func getCurrentPhaseHandler() -> (any GamePhaseProtocol)? {
        stubbedCurrentPhaseHandler
    }

    func getSubPhaseHandler(for subPhase: ActionSubPhase) -> ActionSubPhaseHandler? {
        stubbedSubPhaseHandler
    }

    func getHandlerForCard(_ card: NinjaCard) -> ActionSubPhaseHandler? {
        stubbedSubPhaseHandler
    }

    func makePhaseContext() -> PhaseContext {
        PhaseContext(
            syncService: syncService ?? MockGameSyncService(),
            allPlayers: players,
            roundParticipantIds: players.map { $0.id },
            round: round,
            subPhase: subPhase,
            currentExecution: currentExecution
        )
    }

    // MARK: - Call Trackers

    var updateExecutionQueueEntryCalls: [(
        execution: CurrentExecution,
        status: ExecutionQueueStatus?,
        targetIds: [String]?,
        targetNames: [String]?,
        note: String?
    )] = []

    func updateExecutionQueueEntry(
        matching execution: CurrentExecution,
        status: ExecutionQueueStatus?,
        targetIds: [String]?,
        targetNames: [String]?,
        note: String?
    ) async {
        updateExecutionQueueEntryCalls.append((execution, status, targetIds, targetNames, note))
    }

    // MARK: - Convenience Builder

    static func make(
        phase: GamePhase = .drafting,
        subPhase: ActionSubPhase? = nil,
        step: ActionStep? = nil,
        required: [String] = [],
        completed: [String] = [],
        players: [Player] = [],
        syncService: MockGameSyncService? = nil
    ) -> (context: MockHandlerContext, mock: MockGameSyncService) {
        let mock = syncService ?? MockGameSyncService()
        let ctx = MockHandlerContext()
        ctx.syncService = mock
        ctx.phase = phase
        ctx.subPhase = subPhase
        ctx.step = step
        ctx.progress = GameProgress(required: required, completed: completed)
        ctx.players = players
        ctx.roundParticipantPlayers = players.filter { $0.isAlive }
        return (ctx, mock)
    }
}
