//
//  ReactionResolverTests.swift
//  NinjaNightTests
//
//  反制牌結算測試（ReactionResolver.finalize）
//  對應生產路徑：ActionSubPhaseHandler.handleCounterAttackReaction
//                JoninPhaseHandler.handleKillDecision
//

import XCTest
@testable import NinjaNight

final class ReactionResolverTests: XCTestCase {

    private var sut: ReactionResolver!

    override func setUpWithError() throws {
        sut = ReactionResolver()
    }

    override func tearDownWithError() throws {
        sut = nil
    }

    // MARK: - Helpers

    private func makePlayer(
        id: String = "player1",
        name: String = "測試玩家",
        isAlive: Bool = true,
        hand: [NinjaCard] = []
    ) -> Player {
        Player(
            id: id, userId: "user_\(id)", displayName: name,
            isHost: false, isReady: true,
            factionCard: FactionCard(faction: .crane, number: 1),
            hand: hand, isAlive: isAlive, honorPoints: 0,
            status: isAlive ? .waiting : .dead
        )
    }

    private func makeGameState(players: [Player]) -> GameState {
        GameState(phase: .action, subPhase: .blindAssassin, round: 1, countdown: 30, players: players)
    }

    private func makeAction(cardType: NinjaCardType, targetId: String) -> PlayerAction {
        PlayerAction(playerId: "actor", cardType: cardType, targetId: targetId, subPhase: .blindAssassin)
    }

    private func makeReaction(counterType: String) -> SubmissionData.ReactionData {
        SubmissionData.ReactionData(interactionId: UUID().uuidString, accept: true, data: ["counterType": counterType])
    }

    // MARK: - Blind Assassin

    func testFinalizeBlindAssassin_NoCounter_ShouldKillTarget() {
        let actor  = makePlayer(id: "actor")
        let target = makePlayer(id: "target")
        let state  = makeGameState(players: [actor, target])
        let action = makeAction(cardType: .blindAssassin, targetId: "target")

        let result = sut.finalize(action: action, gameState: state, reaction: nil)

        XCTAssertTrue(result.success)
        XCTAssertNotNil(result.killResult)
        XCTAssertTrue(result.killResult?.success ?? false)
        XCTAssertFalse(result.killResult?.wasCountered ?? true)
    }

    func testFinalizeBlindAssassin_MartyrUsed_TargetDiesWithCounter() {
        let actor       = makePlayer(id: "actor")
        let martyrCard  = NinjaCard(type: .martyr, number: 0)
        let target      = makePlayer(id: "target", hand: [martyrCard])
        let state       = makeGameState(players: [actor, target])
        let action      = makeAction(cardType: .blindAssassin, targetId: "target")
        let reaction    = makeReaction(counterType: "martyr")

        let result = sut.finalize(action: action, gameState: state, reaction: reaction)

        XCTAssertTrue(result.success)
        XCTAssertTrue(result.killResult?.wasCountered ?? false)
        XCTAssertEqual(result.killResult?.counterType, .martyr)
        XCTAssertTrue(result.killResult?.success ?? false)   // 目標仍死亡
        XCTAssertFalse(result.killResult?.attackerKilled ?? true)
    }

    func testFinalizeBlindAssassin_ReflectorUsed_AttackerKilled() {
        let actor          = makePlayer(id: "actor")
        let reflectorCard  = NinjaCard(type: .reflector, number: 0)
        let target         = makePlayer(id: "target", hand: [reflectorCard])
        let state          = makeGameState(players: [actor, target])
        let action         = makeAction(cardType: .blindAssassin, targetId: "target")
        let reaction       = makeReaction(counterType: "reflector")

        let result = sut.finalize(action: action, gameState: state, reaction: reaction)

        XCTAssertTrue(result.success)
        XCTAssertTrue(result.killResult?.wasCountered ?? false)
        XCTAssertEqual(result.killResult?.counterType, .reflector)
        XCTAssertFalse(result.killResult?.success ?? true)   // 目標存活
        XCTAssertTrue(result.killResult?.attackerKilled ?? false)
    }
}
