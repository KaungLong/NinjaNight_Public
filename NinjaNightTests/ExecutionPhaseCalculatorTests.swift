//
//  ExecutionPhaseCalculatorTests.swift
//  NinjaNightTests
//
//  對應 spec/features/execution_phase_ui_state.feature
//  覆蓋 ExecutionPhaseCalculator.calculate() 的 12 個優先序分支
//

import XCTest
@testable import NinjaNight

final class ExecutionPhaseCalculatorTests: XCTestCase {

    // MARK: - Helpers

    private func makePlayer(id: String, name: String = "Player") -> Player {
        Player(
            id: id, userId: "u_\(id)", displayName: name,
            isHost: false, isReady: true,
            factionCard: nil, hand: [], isAlive: true, honorPoints: 0, status: .waiting
        )
    }

    private func makePending(
        type: InteractionType,
        from: String = "p1",
        to: String = "p2",
        status: InteractionStatus = .waiting
    ) -> PendingInteraction {
        PendingInteraction(type: type, fromPlayerId: from, toPlayerId: to, status: status)
    }

    private func baseCtx(
        localPlayerId: String? = "p1",
        pendingInteraction: PendingInteraction? = nil,
        revealedInfo: RevealedInfo? = nil,
        currentExecution: CurrentExecution? = nil,
        hasSubmittedTarget: Bool = false,
        needsMyAction: Bool = true,
        isRevealConfirmationReady: Bool = false,
        players: [Player] = []
    ) -> ExecutionPhaseCalculator.Context {
        ExecutionPhaseCalculator.Context(
            localPlayerId: localPlayerId,
            pendingInteraction: pendingInteraction,
            revealedInfo: revealedInfo,
            currentExecution: currentExecution,
            hasSubmittedTarget: hasSubmittedTarget,
            needsMyAction: needsMyAction,
            isRevealConfirmationReady: isRevealConfirmationReady,
            players: players
        )
    }

    // MARK: - Branch 1: underAttack（我是目標的反制）

    func testCalculate_CounterAttackTargetIsMe_ReturnsUnderAttack() {
        let pending = makePending(type: .counterAttack, from: "p2", to: "p1")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending)
        guard case .underAttack(let attackerId) = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected underAttack")
        }
        XCTAssertEqual(attackerId, "p2")
    }

    func testCalculate_CounterAttackTargetIsOther_NotUnderAttack() {
        let pending = makePending(type: .counterAttack, from: "p3", to: "p2")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending)
        if case .underAttack = ExecutionPhaseCalculator.calculate(ctx) {
            XCTFail("Should not be underAttack when target is someone else")
        }
    }

    // MARK: - Branch 2: killDecision（我是攻擊者）

    func testCalculate_KillDecisionFromMe_ReturnsKillDecision() {
        let pending = makePending(type: .killDecision, from: "p1", to: "p2")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending)
        guard case .killDecision(let targetId) = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected killDecision")
        }
        XCTAssertEqual(targetId, "p2")
    }

    // MARK: - Branch 3: waitingForKillDecision（他人的擊殺決策）

    func testCalculate_KillDecisionFromOther_ReturnsWaitingForKillDecision() {
        let attacker = makePlayer(id: "p2", name: "Alice")
        let pending = makePending(type: .killDecision, from: "p2", to: "p3")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending, players: [attacker])
        guard case .waitingForKillDecision(let name) = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected waitingForKillDecision")
        }
        XCTAssertEqual(name, "Alice")
    }

    func testCalculate_KillDecisionFromOther_UnknownAttacker_ShowsDefault() {
        let pending = makePending(type: .killDecision, from: "unknown_id", to: "p3")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending, players: [])
        guard case .waitingForKillDecision(let name) = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected waitingForKillDecision")
        }
        XCTAssertEqual(name, "未知")
    }

    // MARK: - Branch 4: waitingForCounterAttack（他人被攻擊）

    func testCalculate_CounterAttackToOther_ReturnsWaiting() {
        let target = makePlayer(id: "p3", name: "Bob")
        let pending = makePending(type: .counterAttack, from: "p2", to: "p3")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending, players: [target])
        guard case .waitingForCounterAttack(let name) = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected waitingForCounterAttack")
        }
        XCTAssertEqual(name, "Bob")
    }

    // MARK: - Branch 5: troublemakerReveal

    func testCalculate_ConfirmRevealFromMe_ReturnsTroublemakerReveal() {
        let pending = makePending(type: .confirmReveal, from: "p1", to: "p2")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending)
        guard case .troublemakerReveal = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected troublemakerReveal")
        }
    }

    func testCalculate_ConfirmRevealFromOther_DoesNotReturnTroublemakerReveal() {
        let pending = makePending(type: .confirmReveal, from: "p2", to: "p3")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending)
        if case .troublemakerReveal = ExecutionPhaseCalculator.calculate(ctx) {
            XCTFail("Should not return troublemakerReveal when fromPlayerId is not local")
        }
    }

    // MARK: - Branch 6: soulTraderInteraction

    func testCalculate_SoulTraderChoiceFromMe_ReturnsSoulTraderInteraction() {
        let pending = makePending(type: .soulTraderChoice, from: "p1", to: "p2")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending)
        guard case .soulTraderInteraction = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected soulTraderInteraction")
        }
    }

    // MARK: - Branch 7: gravediggerInteraction

    func testCalculate_GravediggerChoiceFromMe_ReturnsGravediggerInteraction() {
        let pending = makePending(type: .gravediggerChoice, from: "p1", to: "p2")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending)
        guard case .gravediggerInteraction = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected gravediggerInteraction")
        }
    }

    // MARK: - Branch 8: shapeshifterInteraction

    func testCalculate_ShapeshifterConfirmFromMe_ReturnsShapeshifterInteraction() {
        let pending = makePending(type: .shapeshifterConfirm, from: "p1", to: "p2")
        let ctx = baseCtx(localPlayerId: "p1", pendingInteraction: pending)
        guard case .shapeshifterInteraction = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected shapeshifterInteraction")
        }
    }

    // MARK: - Branch 9: selectingTarget（輪到我出牌）

    func testCalculate_MyTurnNoInteractionNoReveal_ReturnsSelectingTarget() {
        let execution = CurrentExecution(playerId: "p1", cardNumber: 1, cardType: "spy")
        let ctx = baseCtx(
            localPlayerId: "p1",
            pendingInteraction: nil,
            revealedInfo: nil,
            currentExecution: execution,
            hasSubmittedTarget: false
        )
        guard case .selectingTarget = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected selectingTarget")
        }
    }

    func testCalculate_MyTurnButAlreadySubmitted_DoesNotReturnSelectingTarget() {
        let execution = CurrentExecution(playerId: "p1", cardNumber: 1, cardType: "spy")
        let ctx = baseCtx(
            localPlayerId: "p1",
            pendingInteraction: nil,
            revealedInfo: nil,
            currentExecution: execution,
            hasSubmittedTarget: true
        )
        if case .selectingTarget = ExecutionPhaseCalculator.calculate(ctx) {
            XCTFail("Should not return selectingTarget when target already submitted")
        }
    }

    // MARK: - Branch 10: myRevealResult / waitingForRevealConfirmation

    func testCalculate_RevealedInfoWithNeedsActionAndReady_ReturnsMyRevealResult() {
        let revealed = RevealedInfo(targetId: "p2", targetName: "Bob")
        let ctx = baseCtx(
            revealedInfo: revealed,
            needsMyAction: true,
            isRevealConfirmationReady: true
        )
        guard case .myRevealResult = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected myRevealResult")
        }
    }

    func testCalculate_RevealedInfoWithNeedsActionButNotReady_ReturnsWaitingForConfirmation() {
        let revealed = RevealedInfo(targetId: "p2", targetName: "Bob")
        let ctx = baseCtx(
            revealedInfo: revealed,
            needsMyAction: true,
            isRevealConfirmationReady: false
        )
        guard case .waitingForRevealConfirmation = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected waitingForRevealConfirmation")
        }
    }

    func testCalculate_RevealedInfoButNotMyAction_ReturnsWaitingForConfirmation() {
        let revealed = RevealedInfo(targetId: "p2", targetName: "Bob")
        let ctx = baseCtx(
            revealedInfo: revealed,
            needsMyAction: false,
            isRevealConfirmationReady: true
        )
        guard case .waitingForRevealConfirmation = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected waitingForRevealConfirmation when needsMyAction is false")
        }
    }

    // MARK: - Branch 11: waitingForTargetSelection（等待他人出牌）

    func testCalculate_OtherPlayerExecution_ReturnsWaitingForTargetSelection() {
        let actor = makePlayer(id: "p2", name: "Charlie")
        let execution = CurrentExecution(playerId: "p2", cardNumber: 2, cardType: "hermit")
        let ctx = baseCtx(
            localPlayerId: "p1",
            currentExecution: execution,
            players: [actor]
        )
        guard case .waitingForTargetSelection(let name) = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected waitingForTargetSelection")
        }
        XCTAssertEqual(name, "Charlie")
    }

    // MARK: - Branch 12: waiting（一般等待）

    func testCalculate_NoContext_ReturnsWaiting() {
        let ctx = baseCtx(localPlayerId: "p1")
        guard case .waiting = ExecutionPhaseCalculator.calculate(ctx) else {
            return XCTFail("Expected waiting")
        }
    }
}
