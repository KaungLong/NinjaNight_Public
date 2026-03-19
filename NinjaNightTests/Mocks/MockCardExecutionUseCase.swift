//
//  MockCardExecutionUseCase.swift
//  NinjaNightTests
//
//  CardExecutionUseCaseProtocol 的測試用假實作
//  InteractionHandler 測試專用（僅需滿足 init 依賴）
//

import Foundation
@testable import NinjaNight

@MainActor
final class MockCardExecutionUseCase: CardExecutionUseCaseProtocol {

    var executionQueue: [(playerId: String, card: NinjaCard)] = []

    func setScoringDependencies(
        scoringProcessedForRound: Int?,
        calculateRoundScoring: @escaping () async throws -> ScoringResult
    ) {}

    func startExecution(
        for subPhase: ActionSubPhase,
        submissionCache: [String: GameSubmission],
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws {}

    func advanceToNextCard(
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws {}

    func updateQueueEntry(
        matching execution: CurrentExecution,
        status: ExecutionQueueStatus?,
        targetIds: [String]?,
        targetNames: [String]?,
        note: String?
    ) async throws {}

    func enqueueImmediateExecutionCardAfterCurrent(
        playerId: String,
        card: NinjaCard,
        sourceNote: String
    ) async throws {}
}
