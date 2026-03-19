//
//  InteractionHandlerTests.swift
//  NinjaNightTests
//
//  InteractionHandler 單元測試
//  策略：注入 MockHandlerContext + MockGameSyncService + MockInteractionHandlerDelegate
//
//  涵蓋：
//    Guard 邏輯：
//      1. observer mode → .failure(invalidAction)，不呼叫 syncService
//      2. expectedTypes 不匹配 → .failure(invalidAction)
//      3. expectedTypes 為 nil → 略過 type 檢查，直接提交
//      4. syncService 為 nil → .failure(syncError)
//    提交成功路徑：
//      5. submitAction 被呼叫，submission.type = .reaction
//      6. delegate.didCompleteWithError(nil) 被呼叫
//      7. .success(()) 回傳
//    CounterResponse data 組裝：
//      8. .useCounter → accept=true, data 含 counterType + cardId
//      9. .decline → accept=false, data["reason"] = "declined"
//     10. .confirmDeath → accept=false, data["reason"] = "no_counter"
//    submitReflectorConfirm：
//     11. type != .reflectorNotify → .failure(invalidAction)，不殺人
//     12. type = .reflectorNotify → 呼叫 killPlayer + setPendingInteraction(nil)
//     13. reflectorNotify 成功 → delegate.didClearInteraction(.reflectorNotify)
//    handleInteraction / clearInteraction：
//     14. handleInteraction → currentInteraction 設定，delegate.didReceiveInteraction 被呼叫
//     15. clearInteraction → delegate.didClearInteraction 被呼叫，currentInteraction 清空
//     16. clearInteraction 無 currentInteraction → delegate 不呼叫
//    State queries：
//     17. isCounterAttackInteraction = true when type = .counterAttack
//     18. isReflectorNotifyInteraction = true when type = .reflectorNotify
//     19. isSoulTraderInteraction = true for soulTraderChoice/viewFaction/viewTokens
//     20. isGravediggerInteraction = true for gravediggerChoice/gravediggerAction
//

import XCTest
@testable import NinjaNight

@MainActor
final class InteractionHandlerTests: XCTestCase {

    private var sut: InteractionHandler!
    private var ctx: MockHandlerContext!
    private var mock: MockGameSyncService!
    private var delegate: MockInteractionHandlerDelegate!

    override func setUp() async throws {
        try await super.setUp()
        let pair = MockHandlerContext.make(
            phase: .action,
            required: ["p1"],
            completed: [],
            players: [.mock(id: "p1")]
        )
        ctx = pair.context
        mock = pair.mock
        ctx.playerId = "p1"
        ctx.canCurrentPlayerSubmit = true

        delegate = MockInteractionHandlerDelegate()
        sut = InteractionHandler(actionExecutionManager: MockCardExecutionUseCase())
        sut.setContext(ctx)
        sut.setDelegate(delegate)
    }

    override func tearDown() async throws {
        sut = nil
        ctx = nil
        mock = nil
        delegate = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func setCounterAttackPending(fromId: String = "attacker", toId: String = "p1") {
        ctx.pendingInteraction = PendingInteraction(
            type: .counterAttack,
            fromPlayerId: fromId,
            toPlayerId: toId,
            data: nil
        )
    }

    private func setReflectorNotifyPending() {
        ctx.pendingInteraction = PendingInteraction(
            type: .reflectorNotify,
            fromPlayerId: "attacker",
            toPlayerId: "p1",
            data: nil
        )
    }

    private func setSoulTraderChoicePending() {
        ctx.pendingInteraction = PendingInteraction(
            type: .soulTraderChoice,
            fromPlayerId: "p1",
            toPlayerId: "target",
            data: ["targetId": "target"]
        )
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Guard: Observer Mode
    // ─────────────────────────────────────────────────────────────────

    func test_submitCounterResponse_observerMode_returnsFailure() async {
        ctx.canCurrentPlayerSubmit = false
        setCounterAttackPending()

        let result = await sut.submitCounterResponse(.decline)

        guard case .failure = result else {
            return XCTFail("觀察者模式應回傳 failure")
        }
        XCTAssertTrue(mock.submittedActions.isEmpty, "觀察者模式不應提交")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Guard: Type Mismatch
    // ─────────────────────────────────────────────────────────────────

    func test_submitCounterResponse_typeMismatch_returnsFailure() async {
        // pending type = soulTraderChoice，但 counterResponse 期望 .counterAttack
        setSoulTraderChoicePending()

        let result = await sut.submitCounterResponse(.decline)

        guard case .failure = result else {
            return XCTFail("類型不匹配應回傳 failure")
        }
        XCTAssertTrue(mock.submittedActions.isEmpty)
    }

    func test_submitMyTokenSelection_nilExpectedTypes_skipsTypeCheck() async {
        // submitSoulTraderMyTokenSelection 傳 expectedTypes = nil
        setSoulTraderChoicePending()

        let result = await sut.submitSoulTraderMyTokenSelection(
            myTokenId: "token_1",
            theirTokenId: nil,
            targetId: "target",
            isRouteA: true
        )

        // 不應因 type check 失敗，直接嘗試提交
        guard case .success = result else {
            return XCTFail("expectedTypes=nil 應略過 type 檢查")
        }
        XCTAssertFalse(mock.submittedActions.isEmpty, "應呼叫 submitAction")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Guard: No SyncService
    // ─────────────────────────────────────────────────────────────────

    func test_submitCounterResponse_noSyncService_returnsFailure() async {
        ctx.syncService = nil
        setCounterAttackPending()

        let result = await sut.submitCounterResponse(.decline)

        guard case .failure = result else {
            return XCTFail("無 syncService 應回傳 failure")
        }
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Happy Path: Submit
    // ─────────────────────────────────────────────────────────────────

    func test_submitCounterResponse_success_callsSubmitAction() async {
        setCounterAttackPending()

        let result = await sut.submitCounterResponse(.decline)

        guard case .success = result else {
            return XCTFail("有效提交應成功")
        }
        XCTAssertFalse(mock.submittedActions.isEmpty, "應呼叫 submitAction")
        XCTAssertEqual(mock.submittedActions.last?.type, .reaction)
    }

    func test_submitCounterResponse_success_callsDelegateWithNilError() async {
        setCounterAttackPending()

        _ = await sut.submitCounterResponse(.decline)

        XCTAssertTrue(delegate.didComplete, "成功後應通知 delegate")
        XCTAssertNil(delegate.lastError, "成功時 error 應為 nil")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // CounterResponse Data 組裝
    // ─────────────────────────────────────────────────────────────────

    func test_counterResponse_useCounter_acceptTrue_containsCardInfo() async {
        setCounterAttackPending()
        let card = NinjaCard.mock(type: .martyr, number: 0)

        _ = await sut.submitCounterResponse(.useCounter(card))

        let submission = mock.submittedActions.last
        guard case .reaction(let data) = submission?.data else {
            return XCTFail("submission 應含 reaction data")
        }
        XCTAssertTrue(data.accept, "useCounter 應 accept=true")
        XCTAssertEqual(data.data?["counterType"], NinjaCardType.martyr.rawValue)
        XCTAssertEqual(data.data?["cardId"], card.id.uuidString)
    }

    func test_counterResponse_decline_acceptFalse_reasonDeclined() async {
        setCounterAttackPending()

        _ = await sut.submitCounterResponse(.decline)

        let submission = mock.submittedActions.last
        guard case .reaction(let data) = submission?.data else {
            return XCTFail("submission 應含 reaction data")
        }
        XCTAssertFalse(data.accept, "decline 應 accept=false")
        XCTAssertEqual(data.data?["reason"], "declined")
    }

    func test_counterResponse_confirmDeath_acceptFalse_reasonNoCounter() async {
        setCounterAttackPending()

        _ = await sut.submitCounterResponse(.confirmDeath)

        let submission = mock.submittedActions.last
        guard case .reaction(let data) = submission?.data else {
            return XCTFail("submission 應含 reaction data")
        }
        XCTAssertFalse(data.accept, "confirmDeath 應 accept=false")
        XCTAssertEqual(data.data?["reason"], "no_counter")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // submitReflectorConfirm
    // ─────────────────────────────────────────────────────────────────

    func test_submitReflectorConfirm_wrongType_returnsFailure() async {
        setCounterAttackPending() // type = .counterAttack，不是 .reflectorNotify

        let result = await sut.submitReflectorConfirm()

        guard case .failure = result else {
            return XCTFail("非 reflectorNotify 應回傳 failure")
        }
        XCTAssertTrue(mock.killedPlayerIds.isEmpty, "不應呼叫 killPlayer")
    }

    func test_submitReflectorConfirm_correctType_callsKillPlayer() async {
        setReflectorNotifyPending()

        _ = await sut.submitReflectorConfirm()

        XCTAssertTrue(mock.killedPlayerIds.contains("p1"), "應擊殺攻擊者（自己）")
    }

    func test_submitReflectorConfirm_correctType_clearsPendingInteraction() async {
        setReflectorNotifyPending()

        _ = await sut.submitReflectorConfirm()

        XCTAssertTrue(mock.setPendingInteractionCallArgs.contains(where: { $0 == nil }),
                      "reflector 確認後應清除 pendingInteraction")
    }

    func test_submitReflectorConfirm_success_delegateClearsReflectorNotify() async {
        setReflectorNotifyPending()

        _ = await sut.submitReflectorConfirm()

        XCTAssertTrue(delegate.clearedInteractionTypes.contains(.reflectorNotify),
                      "應通知 delegate 清除 reflectorNotify")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // handleInteraction / clearInteraction
    // ─────────────────────────────────────────────────────────────────

    func test_handleInteraction_setsCurrentInteraction() {
        let interaction = PendingInteraction(type: .counterAttack, fromPlayerId: "a", toPlayerId: "b", data: nil)

        sut.handleInteraction(interaction)

        XCTAssertEqual(sut.currentInteraction?.type, .counterAttack)
    }

    func test_handleInteraction_callsDelegateDidReceive() {
        let interaction = PendingInteraction(type: .soulTraderChoice, fromPlayerId: "a", toPlayerId: "b", data: nil)

        sut.handleInteraction(interaction)

        XCTAssertEqual(delegate.receivedInteractions.count, 1)
        XCTAssertEqual(delegate.lastInteraction?.type, .soulTraderChoice)
    }

    func test_clearInteraction_withCurrent_callsDelegateClear() {
        let interaction = PendingInteraction(type: .gravediggerChoice, fromPlayerId: "a", toPlayerId: "b", data: nil)
        sut.handleInteraction(interaction)

        sut.clearInteraction()

        XCTAssertTrue(delegate.clearedInteractionTypes.contains(.gravediggerChoice))
        XCTAssertNil(sut.currentInteraction)
    }

    func test_clearInteraction_withoutCurrent_doesNotCallDelegate() {
        sut.clearInteraction()

        XCTAssertTrue(delegate.clearedInteractionTypes.isEmpty, "無互動時不應通知 delegate")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // State Query Properties
    // ─────────────────────────────────────────────────────────────────

    func test_isCounterAttackInteraction_trueWhenCounterAttack() {
        ctx.pendingInteraction = PendingInteraction(type: .counterAttack, fromPlayerId: "a", toPlayerId: "b", data: nil)
        XCTAssertTrue(sut.isCounterAttackInteraction)
    }

    func test_isCounterAttackInteraction_falseWhenOtherType() {
        ctx.pendingInteraction = PendingInteraction(type: .soulTraderChoice, fromPlayerId: "a", toPlayerId: "b", data: nil)
        XCTAssertFalse(sut.isCounterAttackInteraction)
    }

    func test_isReflectorNotifyInteraction_trueWhenReflectorNotify() {
        ctx.pendingInteraction = PendingInteraction(type: .reflectorNotify, fromPlayerId: "a", toPlayerId: "b", data: nil)
        XCTAssertTrue(sut.isReflectorNotifyInteraction)
    }

    func test_isSoulTraderInteraction_trueForAllSoulTraderTypes() {
        for type in [InteractionType.soulTraderChoice, .soulTraderViewFaction, .soulTraderViewTokens] {
            ctx.pendingInteraction = PendingInteraction(type: type, fromPlayerId: "a", toPlayerId: "b", data: nil)
            XCTAssertTrue(sut.isSoulTraderInteraction, "\(type) 應為 soulTrader 互動")
        }
    }

    func test_isGravediggerInteraction_trueForGravediggerTypes() {
        for type in [InteractionType.gravediggerChoice, .gravediggerAction] {
            ctx.pendingInteraction = PendingInteraction(type: type, fromPlayerId: "a", toPlayerId: "b", data: nil)
            XCTAssertTrue(sut.isGravediggerInteraction, "\(type) 應為 gravedigger 互動")
        }
    }
}
