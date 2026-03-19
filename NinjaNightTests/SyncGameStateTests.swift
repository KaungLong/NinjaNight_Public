//
//  SyncGameStateTests.swift
//  NinjaNightTests
//

import XCTest
@testable import NinjaNight

final class SyncGameStateTests: XCTestCase {

    // MARK: - Factory Methods

    func testAction_SetsPhaseAndSubPhase() {
        let sut = SyncGameState.action(subPhase: .spy, step: .cardSelection, round: 2)
        XCTAssertEqual(sut.phase, .action)
        XCTAssertEqual(sut.subPhase, .spy)
        XCTAssertEqual(sut.step, .cardSelection)
        XCTAssertEqual(sut.round, 2)
    }

    func testDrafting_SetsPhase() {
        let sut = SyncGameState.drafting(round: 1)
        XCTAssertEqual(sut.phase, .drafting)
        XCTAssertEqual(sut.round, 1)
        XCTAssertNil(sut.subPhase)
    }

    func testRoundIntro_SetsPhase() {
        let sut = SyncGameState.roundIntro(round: 3)
        XCTAssertEqual(sut.phase, .roundIntro)
        XCTAssertEqual(sut.round, 3)
    }

    func testFactionReveal_SetsPhase() {
        let sut = SyncGameState.factionReveal(round: 1)
        XCTAssertEqual(sut.phase, .factionReveal)
    }

    func testReveal_SetsPhase() {
        let sut = SyncGameState.reveal(round: 2)
        XCTAssertEqual(sut.phase, .reveal)
    }

    func testScoring_SetsPhase() {
        let sut = SyncGameState.scoring(round: 1)
        XCTAssertEqual(sut.phase, .scoring)
    }

    func testFinished_SetsWinnersAndPhase() {
        let sut = SyncGameState.finished(winners: ["p1", "p2"], round: 5)
        XCTAssertEqual(sut.phase, .finished)
        XCTAssertEqual(Set(sut.finalWinners ?? []), Set(["p1", "p2"]))
        XCTAssertEqual(sut.round, 5)
    }

    func testFinished_DefaultRoundIsZero() {
        let sut = SyncGameState.finished(winners: ["p1"])
        XCTAssertEqual(sut.round, 0)
    }

    // MARK: - participationState

    func testParticipationState_KnownPlayer_ReturnsStoredState() {
        var sut = SyncGameState.action(round: 1)
        sut.roundParticipation = ["p1": RoundParticipationState(mode: .spectating)]
        let state = sut.participationState(for: "p1")
        XCTAssertEqual(state.mode, .spectating)
    }

    func testParticipationState_UnknownPlayer_ReturnsActiveDefault() {
        let sut = SyncGameState.action(round: 1)
        let state = sut.participationState(for: "unknown")
        XCTAssertEqual(state.mode, .active)
        XCTAssertEqual(state.isolationRoundsRemaining, 0)
    }

    func testParticipationState_NilRoundParticipation_ReturnsActive() {
        var sut = SyncGameState.action(round: 1)
        sut.roundParticipation = nil
        let state = sut.participationState(for: "p1")
        XCTAssertEqual(state.mode, .active)
    }

    // MARK: - Codable round-trip

    func testCodable_RoundTrip_PreservesPhaseAndRound() throws {
        let original = SyncGameState.action(subPhase: .spy, round: 3)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(SyncGameState.self, from: data)
        XCTAssertEqual(decoded.phase, original.phase)
        XCTAssertEqual(decoded.subPhase, original.subPhase)
        XCTAssertEqual(decoded.round, original.round)
    }

    func testCodable_RoundTrip_RoundParticipation() throws {
        var original = SyncGameState.scoring(round: 2)
        original.roundParticipation = ["p1": RoundParticipationState(mode: .mockControlled)]
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(SyncGameState.self, from: data)
        XCTAssertEqual(decoded.roundParticipation?["p1"]?.mode, .mockControlled)
    }
}

// MARK: - RoundParticipationState Tests

final class RoundParticipationStateTests: XCTestCase {

    func testInit_DefaultMode_IsActive() {
        let sut = RoundParticipationState()
        XCTAssertEqual(sut.mode, .active)
        XCTAssertEqual(sut.isolationRoundsRemaining, 0)
    }

    func testInit_NegativeIsolation_ClampedToZero() {
        let sut = RoundParticipationState(mode: .isolatedThisRound, isolationRoundsRemaining: -5)
        XCTAssertEqual(sut.isolationRoundsRemaining, 0)
    }

    func testCodable_RoundTrip() throws {
        let original = RoundParticipationState(mode: .rejoinNextRound, isolationRoundsRemaining: 2)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(RoundParticipationState.self, from: data)
        XCTAssertEqual(decoded.mode, .rejoinNextRound)
        XCTAssertEqual(decoded.isolationRoundsRemaining, 2)
    }
}

// MARK: - ExecutionQueueEntry Tests

final class ExecutionQueueEntryTests: XCTestCase {

    func testInit_DefaultStatus_IsQueued() {
        let sut = ExecutionQueueEntry(playerId: "p1", cardId: "abc", cardType: "spy", cardNumber: 3)
        XCTAssertEqual(sut.status, .queued)
        XCTAssertNil(sut.targetIds)
        XCTAssertNil(sut.note)
    }

    func testCodable_RoundTrip_WithOptionals() throws {
        let original = ExecutionQueueEntry(
            playerId: "p1", cardId: "abc", cardType: "spy", cardNumber: 3,
            status: .executing, targetIds: ["p2"], targetNames: ["Bob"], note: "some note"
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ExecutionQueueEntry.self, from: data)
        XCTAssertEqual(decoded.status, .executing)
        XCTAssertEqual(decoded.targetIds, ["p2"])
        XCTAssertEqual(decoded.note, "some note")
    }

    func testCodable_MissingStatus_DefaultsToQueued() throws {
        let json = """
        {"playerId":"p1","cardId":"abc","cardType":"spy","cardNumber":3}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(ExecutionQueueEntry.self, from: json)
        XCTAssertEqual(decoded.status, .queued)
    }

    func testExecutionQueueStatus_DisplayText_AllCases() {
        let cases: [(ExecutionQueueStatus, String)] = [
            (.queued, "待執行"),
            (.selectingTarget, "選目標中"),
            (.executing, "NOW"),
            (.interacting, "互動中"),
            (.awaitingConfirmation, "待確認"),
            (.completed, "已完成"),
            (.skipped, "已跳過")
        ]
        for (status, expected) in cases {
            XCTAssertEqual(status.displayText, expected, "Mismatch for \(status)")
        }
    }
}

// MARK: - PendingInteraction Tests

final class PendingInteractionTests: XCTestCase {

    func testInit_DefaultStatus_IsWaiting() {
        let sut = PendingInteraction(
            type: .counterAttack, fromPlayerId: "p1", toPlayerId: "p2"
        )
        XCTAssertEqual(sut.status, .waiting)
        XCTAssertNil(sut.data)
        XCTAssertNil(sut.expiresAt)
    }

    func testRoutingTarget_GravediggerExecute_IsHost() {
        XCTAssertEqual(InteractionType.gravediggerExecute.routingTarget, .host)
    }

    func testRoutingTarget_AllOthers_AreDesignatedPlayer() {
        let designatedTypes: [InteractionType] = [
            .confirmReveal, .exchangeTokens, .counterAttack, .reflectorNotify,
            .selectCard, .killDecision, .soulTraderChoice, .soulTraderViewFaction,
            .soulTraderViewTokens, .soulTraderSelectMyToken, .gravediggerChoice,
            .gravediggerAction, .shapeshifterConfirm
        ]
        for type in designatedTypes {
            XCTAssertEqual(type.routingTarget, .designatedPlayer, "\(type) should route to designatedPlayer")
        }
    }

    func testCodable_RoundTrip() throws {
        let original = PendingInteraction(
            type: .soulTraderChoice, fromPlayerId: "p1", toPlayerId: "p2",
            data: ["key": "value"]
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(PendingInteraction.self, from: data)
        XCTAssertEqual(decoded.type, .soulTraderChoice)
        XCTAssertEqual(decoded.fromPlayerId, "p1")
        XCTAssertEqual(decoded.data?["key"], "value")
    }
}
