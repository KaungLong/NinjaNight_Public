//
//  GameSummaryLoggerTests.swift
//  NinjaNightTests
//
//  覆蓋 GameSummaryLogger 三個 appendXxxIfNeeded 方法的去重行為
//

import XCTest
@testable import NinjaNight

@MainActor
final class GameSummaryLoggerTests: XCTestCase {

    private var sut: GameSummaryLogger!
    private var logService: GameLogService!

    override func setUp() async throws {
        try await super.setUp()
        sut = GameSummaryLogger()
        logService = GameLogService()
    }

    override func tearDown() async throws {
        sut = nil
        logService = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func makePlayer(id: String, name: String, honorPoints: Int = 0) -> Player {
        Player(
            id: id, userId: "u_\(id)", displayName: name,
            isHost: false, isReady: true,
            factionCard: nil, hand: [], isAlive: true,
            honorPoints: honorPoints, status: .waiting
        )
    }

    private func makeRoundResult(
        winner: RoundWinner = .lotus,
        mastermindHolder: String? = nil,
        tokenRecipients: [String] = []
    ) -> RoundResult {
        RoundResult(
            winner: winner,
            mastermindHolder: mastermindHolder,
            lotusAlivePlayers: [],
            craneAlivePlayers: [],
            roninAlivePlayers: [],
            tokenRecipients: tokenRecipients
        )
    }

    // MARK: - appendRevealSummaryIfNeeded

    func testReveal_AppendsOnFirstCall() {
        let state = SyncGameState(phase: .reveal, round: 1, roundResult: makeRoundResult())
        sut.appendRevealSummaryIfNeeded(state: state, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 1)
    }

    func testReveal_DoesNotAppendWhenPhaseIsNotReveal() {
        let state = SyncGameState(phase: .action, round: 1, roundResult: makeRoundResult())
        sut.appendRevealSummaryIfNeeded(state: state, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 0)
    }

    func testReveal_DeduplicatesSameRound() {
        let state = SyncGameState(phase: .reveal, round: 2, roundResult: makeRoundResult())
        sut.appendRevealSummaryIfNeeded(state: state, players: [], to: logService)
        sut.appendRevealSummaryIfNeeded(state: state, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 1, "Second call for same round should be suppressed")
    }

    func testReveal_AppendsForNewRound() {
        let state1 = SyncGameState(phase: .reveal, round: 1, roundResult: makeRoundResult())
        let state2 = SyncGameState(phase: .reveal, round: 2, roundResult: makeRoundResult())
        sut.appendRevealSummaryIfNeeded(state: state1, players: [], to: logService)
        sut.appendRevealSummaryIfNeeded(state: state2, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 2)
    }

    func testReveal_SkipsWhenNoRoundResult() {
        let state = SyncGameState(phase: .reveal, round: 1, roundResult: nil)
        sut.appendRevealSummaryIfNeeded(state: state, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 0)
    }

    func testReveal_LogContainsRoundNumber() {
        let state = SyncGameState(phase: .reveal, round: 3, roundResult: makeRoundResult())
        sut.appendRevealSummaryIfNeeded(state: state, players: [], to: logService)
        let log = logService.logs.first
        XCTAssertTrue(log?.publicMessage.contains("3") == true)
    }

    func testReveal_LogContainsMastermindHolderName() {
        let players = [makePlayer(id: "p1", name: "忍者A")]
        let result = makeRoundResult(mastermindHolder: "p1")
        let state = SyncGameState(phase: .reveal, round: 1, roundResult: result)
        sut.appendRevealSummaryIfNeeded(state: state, players: players, to: logService)
        let log = logService.logs.first
        XCTAssertTrue(log?.publicMessage.contains("忍者A") == true)
    }

    // MARK: - appendScoringSummaryIfNeeded

    func testScoring_AppendsOnFirstCall() {
        let state = SyncGameState(phase: .scoring, round: 1, roundResult: makeRoundResult())
        sut.appendScoringSummaryIfNeeded(state: state, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 1)
    }

    func testScoring_DeduplicatesSameRound() {
        let state = SyncGameState(phase: .scoring, round: 1, roundResult: makeRoundResult())
        sut.appendScoringSummaryIfNeeded(state: state, players: [], to: logService)
        sut.appendScoringSummaryIfNeeded(state: state, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 1)
    }

    func testScoring_IndependentDedupFromReveal() {
        let revealState = SyncGameState(phase: .reveal, round: 1, roundResult: makeRoundResult())
        let scoringState = SyncGameState(phase: .scoring, round: 1, roundResult: makeRoundResult())
        sut.appendRevealSummaryIfNeeded(state: revealState, players: [], to: logService)
        sut.appendScoringSummaryIfNeeded(state: scoringState, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 2, "Reveal and Scoring use separate dedup state")
    }

    // MARK: - appendFinishedSummaryIfNeeded

    func testFinished_AppendsOnFirstCall() {
        let state = SyncGameState(phase: .finished, round: 3, finalWinners: ["p1"])
        sut.appendFinishedSummaryIfNeeded(state: state, players: [], currentRound: 3, to: logService)
        XCTAssertEqual(logService.logs.count, 1)
    }

    func testFinished_DeduplicatesBySameRoundAndWinners() {
        let state = SyncGameState(phase: .finished, round: 3, finalWinners: ["p1"])
        sut.appendFinishedSummaryIfNeeded(state: state, players: [], currentRound: 3, to: logService)
        sut.appendFinishedSummaryIfNeeded(state: state, players: [], currentRound: 3, to: logService)
        XCTAssertEqual(logService.logs.count, 1)
    }

    func testFinished_AppendsWhenWinnersChange() {
        let state1 = SyncGameState(phase: .finished, round: 3, finalWinners: ["p1"])
        let state2 = SyncGameState(phase: .finished, round: 3, finalWinners: ["p2"])
        sut.appendFinishedSummaryIfNeeded(state: state1, players: [], currentRound: 3, to: logService)
        sut.appendFinishedSummaryIfNeeded(state: state2, players: [], currentRound: 3, to: logService)
        XCTAssertEqual(logService.logs.count, 2)
    }

    func testFinished_EmptyWinners_UsesFallbackText() {
        let state = SyncGameState(phase: .finished, round: 1, finalWinners: [])
        sut.appendFinishedSummaryIfNeeded(state: state, players: [], currentRound: 1, to: logService)
        let log = logService.logs.first
        XCTAssertTrue(log?.publicMessage.contains("同步中") == true)
    }

    func testFinished_SkipsWhenPhaseIsNotFinished() {
        let state = SyncGameState(phase: .scoring, round: 1, finalWinners: ["p1"])
        sut.appendFinishedSummaryIfNeeded(state: state, players: [], currentRound: 1, to: logService)
        XCTAssertEqual(logService.logs.count, 0)
    }

    // MARK: - reset

    func testReset_ClearsRevealDedup() {
        let state = SyncGameState(phase: .reveal, round: 1, roundResult: makeRoundResult())
        sut.appendRevealSummaryIfNeeded(state: state, players: [], to: logService)
        sut.reset()
        logService.clear()  // clear GameLogService dedup window too
        sut.appendRevealSummaryIfNeeded(state: state, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 1, "After reset, same round should be logged again")
    }

    func testReset_ClearsScoringDedup() {
        let state = SyncGameState(phase: .scoring, round: 1, roundResult: makeRoundResult())
        sut.appendScoringSummaryIfNeeded(state: state, players: [], to: logService)
        sut.reset()
        logService.clear()  // clear GameLogService dedup window too
        sut.appendScoringSummaryIfNeeded(state: state, players: [], to: logService)
        XCTAssertEqual(logService.logs.count, 1)
    }

    func testReset_ClearsFinishedDedup() {
        let state = SyncGameState(phase: .finished, round: 1, finalWinners: ["p1"])
        sut.appendFinishedSummaryIfNeeded(state: state, players: [], currentRound: 1, to: logService)
        sut.reset()
        sut.appendFinishedSummaryIfNeeded(state: state, players: [], currentRound: 1, to: logService)
        XCTAssertEqual(logService.logs.count, 2)
    }
}
