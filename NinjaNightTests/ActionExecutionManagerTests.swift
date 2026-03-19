//
//  ActionExecutionManagerTests.swift
//  NinjaNightTests
//
//  ActionExecutionManager 單元測試
//  測試策略：注入 MockHandlerContext（含 MockGameSyncService），
//  驗證執行佇列管理、Firebase 寫入順序與路由決策
//
//  涵蓋：
//    1. startExecution — 空 cache → 直接推進子階段
//    2. startExecution — 有匹配牌 → 建立 timeline、清除提交、寫入佇列
//    3. startExecution — 牌型不匹配 → 不收集
//    4. startExecution — skipped 提交 → 不收集
//    5. startExecution — 移除已選牌後更新手牌
//    6. startExecution — 第一張牌無 handler → 進入目標選擇狀態
//    7. startExecution — 無 handler 時子階段進展（spy → hermit）
//    8. advanceToNextCard — 死亡玩家跳過並記錄 log
//    9. advanceToNextCard — 佇列清空後推進子階段
//    10. enqueueImmediateExecutionCardAfterCurrent — 防重入
//    11. updateQueueEntry — 按 CurrentExecution 找到並更新狀態
//

import XCTest
@testable import NinjaNight

@MainActor
final class ActionExecutionManagerTests: XCTestCase {

    private var sut: ActionExecutionManager!
    private var ctx: MockHandlerContext!
    private var mock: MockGameSyncService!

    override func setUp() async throws {
        try await super.setUp()
        sut = ActionExecutionManager()
        let pair = MockHandlerContext.make(
            phase: .action,
            subPhase: .spy,
            players: [.mock(id: "p1", displayName: "Alice"), .mock(id: "p2", displayName: "Bob")]
        )
        ctx = pair.context
        mock = pair.mock
        sut.setContext(ctx)
    }

    override func tearDown() async throws {
        sut = nil
        ctx = nil
        mock = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func cardSelectionSubmission(
        playerId: String,
        cards: [NinjaCard],
        skipped: Bool = false
    ) -> GameSubmission {
        GameSubmission(
            playerId: playerId,
            type: .cardSelection,
            data: .cardSelection(SubmissionData.CardSelectionData(cards: cards, skipped: skipped))
        )
    }

    private func makeSpyCard(number: Int = 1) -> NinjaCard {
        NinjaCard.mock(type: .spy, number: number)
    }

    private func stubbedScoringDependency() {
        sut.setScoringDependencies(
            scoringProcessedForRound: nil,
            calculateRoundScoring: {
                ScoringResult(
                    result: RoundResult(winner: .lotus),
                    drawnTokens: [:],
                    finalWinners: []
                )
            }
        )
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 1: startExecution — 空 cache
    // ─────────────────────────────────────────────────────────────────

    func test_startExecution_emptyCache_advancesToNextSubPhase() async throws {
        // spy(1) → next = hermit(2)
        ctx.subPhase = .spy

        try await sut.startExecution(
            for: .spy,
            submissionCache: [:],
            processedExecutionKeyUpdater: { _ in }
        )

        // advanceToNextSubPhase → updateState(.action subPhase: .hermit)
        let lastState = mock.updatedStates.last
        XCTAssertEqual(lastState?.phase, .action)
        XCTAssertEqual(lastState?.subPhase, .hermit, "空佇列應推進至 hermit 子階段")
    }

    func test_startExecution_emptyCache_clearsExecutionQueue() async throws {
        ctx.subPhase = .spy

        try await sut.startExecution(
            for: .spy,
            submissionCache: [:],
            processedExecutionKeyUpdater: { _ in }
        )

        // syncQueueToFirebase 以 nil 清除佇列
        // updatedExecutionQueues 是 [[ExecutionQueueEntry]?]，需展開比較
        XCTAssertFalse(mock.updatedExecutionQueues.isEmpty, "空佇列時應呼叫 updateExecutionQueue")
        let lastUpdate = mock.updatedExecutionQueues.last!
        XCTAssertNil(lastUpdate, "空執行佇列應同步 nil 至 Firebase")
    }

    func test_startExecution_emptyCache_updatesProgressForAllAlivePlayers() async throws {
        ctx.subPhase = .spy
        ctx.roundParticipantPlayers = [.mock(id: "p1"), .mock(id: "p2")]

        try await sut.startExecution(
            for: .spy,
            submissionCache: [:],
            processedExecutionKeyUpdater: { _ in }
        )

        let lastProgress = mock.updatedProgresses.last
        XCTAssertEqual(Set(lastProgress?.required ?? []), Set(["p1", "p2"]),
                       "推進子階段應要求所有存活玩家完成")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 2: startExecution — 有匹配牌
    // ─────────────────────────────────────────────────────────────────

    func test_startExecution_withMatchingCard_clearsAllPlayerSubmissions() async throws {
        let spyCard = makeSpyCard()
        mock.stubbedPlayerHands["p1"] = [spyCard]
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spyCard])
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        // 所有玩家（p1, p2）提交都應被清除
        XCTAssertTrue(mock.clearedSubmissions.contains("p1"), "p1 提交應被清除")
        XCTAssertTrue(mock.clearedSubmissions.contains("p2"), "p2 提交應被清除")
    }

    func test_startExecution_withMatchingCard_syncsTimelineToFirebase() async throws {
        let spyCard = makeSpyCard(number: 2)
        mock.stubbedPlayerHands["p1"] = [spyCard]
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spyCard])
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        // 至少一次 updateExecutionQueue 包含非 nil 佇列
        let nonNilUpdates = mock.updatedExecutionQueues.compactMap { $0 }
        XCTAssertFalse(nonNilUpdates.isEmpty, "執行時間軸應同步至 Firebase")
        let firstTimeline = nonNilUpdates.first!
        XCTAssertEqual(firstTimeline.count, 1)
        XCTAssertEqual(firstTimeline[0].playerId, "p1")
        XCTAssertEqual(firstTimeline[0].cardNumber, 2)
        XCTAssertEqual(firstTimeline[0].status, .queued)
    }

    func test_startExecution_withMatchingCard_appendsCardPlayedLog() async throws {
        let spyCard = makeSpyCard()
        mock.stubbedPlayerHands["p1"] = [spyCard]
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spyCard])
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        let cardPlayedLogs = mock.appendedLogs.filter { $0.type == .cardPlayed }
        XCTAssertFalse(cardPlayedLogs.isEmpty, "應記錄出牌日誌")
        XCTAssertEqual(cardPlayedLogs[0].actorId, "p1")
    }

    func test_startExecution_playerWhoSkipped_appendsCardSkippedLog() async throws {
        // p1 有牌，p2 是 roundParticipant 但 skipped
        let spyCard = makeSpyCard()
        mock.stubbedPlayerHands["p1"] = [spyCard]
        ctx.roundParticipantPlayers = [.mock(id: "p1"), .mock(id: "p2")]
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spyCard])
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        let skippedLogs = mock.appendedLogs.filter { $0.type == .cardSkipped }
        XCTAssertFalse(skippedLogs.isEmpty, "未出牌玩家應記錄跳過日誌")
        XCTAssertEqual(skippedLogs[0].actorId, "p2")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 3: startExecution — 牌型不匹配
    // ─────────────────────────────────────────────────────────────────

    func test_startExecution_nonMatchingCardType_treatedAsEmpty() async throws {
        // p1 提交 hermit 牌，但執行 spy 子階段
        let hermitCard = NinjaCard.mock(type: .hermit, number: 1)
        mock.stubbedPlayerHands["p1"] = [hermitCard]
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [hermitCard])
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        // 無匹配牌 → 直接推進到下個子階段
        let lastState = mock.updatedStates.last
        XCTAssertEqual(lastState?.subPhase, .hermit,
                       "牌型不匹配應視為空佇列，推進至 hermit 子階段")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 4: startExecution — skipped 提交
    // ─────────────────────────────────────────────────────────────────

    func test_startExecution_skippedSubmission_notCollected() async throws {
        let spyCard = makeSpyCard()
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spyCard], skipped: true)
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        // skipped → 視為空 → 推進子階段
        let lastState = mock.updatedStates.last
        XCTAssertEqual(lastState?.subPhase, .hermit, "skipped 提交不應被收集")
        let cardPlayedLogs = mock.appendedLogs.filter { $0.type == .cardPlayed }
        XCTAssertTrue(cardPlayedLogs.isEmpty, "skipped 提交不應記錄 cardPlayed")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 5: startExecution — 移除已選牌
    // ─────────────────────────────────────────────────────────────────

    func test_startExecution_removesSelectedCardFromPlayerHand() async throws {
        let spyCard = makeSpyCard(number: 1)
        let otherCard = NinjaCard.mock(type: .hermit, number: 2)
        mock.stubbedPlayerHands["p1"] = [spyCard, otherCard]
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spyCard])
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        // 手牌更新：只剩 otherCard
        let updatedHand = mock.updatedPlayerHands.first(where: { $0.playerId == "p1" })?.cards
        XCTAssertNotNil(updatedHand, "p1 的手牌應被更新")
        XCTAssertEqual(updatedHand?.count, 1, "已選牌應從手牌移除")
        XCTAssertEqual(updatedHand?.first?.type, .hermit, "剩餘手牌應為 hermit")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 6: startExecution — 無 handler → 目標選擇
    // ─────────────────────────────────────────────────────────────────

    func test_startExecution_noHandler_entersTargetSelectionState() async throws {
        // 不設 stubbedSubPhaseHandler → nil → 走目標選擇路徑
        let spyCard = makeSpyCard(number: 3)
        mock.stubbedPlayerHands["p1"] = [spyCard]
        ctx.subPhase = .spy
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spyCard])
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        // setupTargetSelection → updateState step: .execution + updateProgress requiring p1
        let executionStates = mock.updatedStates.filter { $0.step == .execution }
        XCTAssertFalse(executionStates.isEmpty, "無 handler 應進入目標選擇狀態（step: .execution）")

        let lastState = executionStates.last!
        XCTAssertEqual(lastState.currentExecution?.playerId, "p1")
        XCTAssertEqual(lastState.currentExecution?.cardNumber, 3)

        let lastProgress = mock.updatedProgresses.last
        XCTAssertEqual(lastProgress?.required, ["p1"], "目標選擇狀態應只要求 p1 完成")
    }

    func test_startExecution_multipleCards_sortedByNumber_firstExecutedIsLowest() async throws {
        let spy3 = makeSpyCard(number: 3)
        let spy1 = makeSpyCard(number: 1)
        mock.stubbedPlayerHands["p1"] = [spy3]
        mock.stubbedPlayerHands["p2"] = [spy1]
        ctx.subPhase = .spy
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spy3]),
            "p2": cardSelectionSubmission(playerId: "p2", cards: [spy1])
        ]

        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        // 第一張執行的是 number: 1（p2）
        let executionStates = mock.updatedStates.filter { $0.step == .execution }
        let firstExecution = executionStates.first?.currentExecution
        XCTAssertEqual(firstExecution?.playerId, "p2", "編號最小的牌應最先執行")
        XCTAssertEqual(firstExecution?.cardNumber, 1)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 8: advanceToNextCard — 死亡玩家跳過
    // ─────────────────────────────────────────────────────────────────

    func test_advanceToNextCard_deadPlayer_skipsAndAppendsLog() async throws {
        let deadCard = makeSpyCard(number: 2)
        // 預先注入一個死亡玩家的佇列
        sut.executionQueue = [
            (playerId: "p2", card: deadCard)
        ]
        ctx.players = [
            .mock(id: "p1", displayName: "Alice", isAlive: true),
            .mock(id: "p2", displayName: "Bob", isAlive: false)
        ]
        ctx.roundParticipantPlayers = ctx.players
        ctx.subPhase = .spy

        try await sut.advanceToNextCard(processedExecutionKeyUpdater: { _ in })

        // 死亡玩家跳過 → skipped log
        let skippedLogs = mock.appendedLogs.filter { $0.type == .cardSkipped }
        XCTAssertFalse(skippedLogs.isEmpty, "死亡玩家應記錄跳過日誌")

        // 佇列空 → 推進子階段
        let lastState = mock.updatedStates.last
        XCTAssertEqual(lastState?.subPhase, .hermit, "死亡玩家跳過後應推進至 hermit")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 9: advanceToNextCard — 空佇列推進子階段
    // ─────────────────────────────────────────────────────────────────

    func test_advanceToNextCard_emptyQueue_advancesToNextSubPhase() async throws {
        // executionQueue 已空
        sut.executionQueue = []
        ctx.subPhase = .spy
        ctx.roundParticipantPlayers = [.mock(id: "p1")]

        try await sut.advanceToNextCard(processedExecutionKeyUpdater: { _ in })

        let lastState = mock.updatedStates.last
        XCTAssertEqual(lastState?.subPhase, .hermit, "空佇列應立即推進至 hermit")
    }

    func test_advanceToNextCard_lastSubPhase_joninEndsAction() async throws {
        sut.executionQueue = []
        ctx.subPhase = .jonin    // jonin.next == nil → 進入 reveal
        ctx.roundParticipantPlayers = [.mock(id: "p1")]
        stubbedScoringDependency()

        try await sut.advanceToNextCard(processedExecutionKeyUpdater: { _ in })

        // reveal 階段
        let lastState = mock.updatedStates.last
        XCTAssertEqual(lastState?.phase, .reveal, "上忍結束後應進入 reveal 階段")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 10: enqueueImmediateExecutionCardAfterCurrent — 防重入
    // ─────────────────────────────────────────────────────────────────

    func test_enqueueImmediateExecutionCard_sameTwice_notDuplicated() async throws {
        let card = makeSpyCard()

        try await sut.enqueueImmediateExecutionCardAfterCurrent(
            playerId: "p1", card: card, sourceNote: "test"
        )
        try await sut.enqueueImmediateExecutionCardAfterCurrent(
            playerId: "p1", card: card, sourceNote: "test"
        )

        // executionQueue 應只有一張
        XCTAssertEqual(sut.executionQueue.count, 1, "防重入：同一張牌不應重複插入 executionQueue")
    }

    func test_enqueueImmediateExecutionCard_differentCard_bothInserted() async throws {
        let card1 = NinjaCard(type: .spy, number: 1)
        let card2 = NinjaCard(type: .spy, number: 2)

        try await sut.enqueueImmediateExecutionCardAfterCurrent(
            playerId: "p1", card: card1, sourceNote: "test"
        )
        try await sut.enqueueImmediateExecutionCardAfterCurrent(
            playerId: "p1", card: card2, sourceNote: "test"
        )

        XCTAssertEqual(sut.executionQueue.count, 2, "不同卡牌應各自插入")
    }

    func test_enqueueImmediateExecutionCard_syncsTlFirebase() async throws {
        let card = makeSpyCard(number: 4)

        try await sut.enqueueImmediateExecutionCardAfterCurrent(
            playerId: "p1", card: card, sourceNote: "test"
        )

        XCTAssertFalse(mock.updatedExecutionQueues.isEmpty, "插入立即執行牌後應同步 Firebase")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 11: updateQueueEntry — 按 CurrentExecution 更新狀態
    // ─────────────────────────────────────────────────────────────────

    func test_updateQueueEntry_updatesStatusAndSyncsFirebase() async throws {
        // 先建立 timeline
        let spyCard = makeSpyCard(number: 2)
        mock.stubbedPlayerHands["p1"] = [spyCard]
        let cache: [String: GameSubmission] = [
            "p1": cardSelectionSubmission(playerId: "p1", cards: [spyCard])
        ]
        try await sut.startExecution(
            for: .spy,
            submissionCache: cache,
            processedExecutionKeyUpdater: { _ in }
        )

        let execution = CurrentExecution(
            playerId: "p1",
            cardNumber: 2,
            cardType: NinjaCardType.spy.rawValue
        )

        try await sut.updateQueueEntry(
            matching: execution,
            status: .completed,
            targetIds: ["p2"],
            targetNames: ["Bob"],
            note: "測試完成"
        )

        // 最後一次 updateExecutionQueue 應反映新狀態
        let lastQueue = mock.updatedExecutionQueues.last ?? nil
        XCTAssertNotNil(lastQueue, "更新後應同步 Firebase")
        let entry = lastQueue?.first(where: { $0.playerId == "p1" })
        XCTAssertEqual(entry?.status, .completed, "entry 狀態應更新為 completed")
        XCTAssertEqual(entry?.targetIds, ["p2"], "targetIds 應更新")
        XCTAssertEqual(entry?.note, "測試完成", "note 應更新")
    }
}
