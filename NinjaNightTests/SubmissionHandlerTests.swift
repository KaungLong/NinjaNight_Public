//
//  SubmissionHandlerTests.swift
//  NinjaNightTests
//
//  SubmissionHandler 單元測試
//  測試策略：注入 MockHandlerContext + MockGameSyncService，
//  驗證 handleSubmission 的 guard / routing 邏輯與 Firebase 寫入結果
//
//  涵蓋：
//    1. shouldSkipDuplicate — 已完成玩家跳過，輪抽例外緩存
//    2. shouldRejectStaleConfirmation — 無效階段的 confirmation 被清除
//    3. 非 required 玩家 — 一律清除並返回
//    4. 一般路由 — 緩存提交、更新 progress
//    5. action.execution confirmation — 標記 progress 完成
//

import XCTest
@testable import NinjaNight

@MainActor
final class SubmissionHandlerTests: XCTestCase {

    private var sut: SubmissionHandler!
    private var ctx: MockHandlerContext!
    private var mock: MockGameSyncService!

    override func setUp() async throws {
        try await super.setUp()
        sut = SubmissionHandler()
        let pair = MockHandlerContext.make(
            phase: .drafting,
            required: ["p1", "p2"],
            completed: [],
            players: [.mock(id: "p1"), .mock(id: "p2")]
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

    private func draftSubmission(playerId: String) -> GameSubmission {
        GameSubmission(
            playerId: playerId,
            type: .draftSelection,
            data: .draft(SubmissionData.DraftData(
                round: 1,
                keptCardIndex: 0,
                keptCard: SubmissionData.DraftData.CardInfo(type: "spy", number: 1)
            ))
        )
    }

    private func confirmationSubmission(playerId: String) -> GameSubmission {
        GameSubmission(
            playerId: playerId,
            type: .confirmation,
            data: .confirm(confirmed: true)
        )
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 1: shouldSkipDuplicate
    // ─────────────────────────────────────────────────────────────────

    func test_handleSubmission_alreadyCompleted_clearsSubmissionAndSkips() async {
        ctx.progress = GameProgress(required: ["p1", "p2"], completed: ["p1"])
        let submission = draftSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertTrue(mock.clearedSubmissions.contains("p1"), "已完成玩家的提交應被清除")
        XCTAssertTrue(mock.updatedProgresses.isEmpty, "已完成玩家不應更新 progress")
    }

    func test_handleSubmission_draftingPhase_alreadyCompleted_stillCachesSubmission() async {
        ctx.phase = .drafting
        ctx.progress = GameProgress(required: ["p1", "p2"], completed: ["p1"])
        let submission = draftSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertNotNil(sut.submissionCache["p1"], "輪抽已完成玩家仍應緩存 draftSelection 提交")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 2: shouldRejectStaleConfirmation
    // ─────────────────────────────────────────────────────────────────

    func test_handleSubmission_staleConfirmation_draftingPhase_clearsAndSkips() async {
        ctx.phase = .drafting
        ctx.progress = GameProgress(required: ["p1"], completed: [])
        let submission = confirmationSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertTrue(mock.clearedSubmissions.contains("p1"), "輪抽階段的 confirmation 應被清除（過期）")
        XCTAssertTrue(mock.updatedProgresses.isEmpty, "過期 confirmation 不應更新 progress")
    }

    func test_handleSubmission_confirmation_revealPhase_isNotStale() async {
        ctx.phase = .reveal
        ctx.progress = GameProgress(required: ["p1"], completed: [])
        let submission = confirmationSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        // reveal 是 validPhase，不應因 stale guard 被清除
        // progress 應被更新（p1 完成）
        XCTAssertFalse(mock.updatedProgresses.isEmpty, "reveal 階段的 confirmation 應正常更新 progress")
    }

    func test_handleSubmission_confirmation_factionRevealPhase_isNotStale() async {
        ctx.phase = .factionReveal
        ctx.progress = GameProgress(required: ["p1"], completed: [])
        let submission = confirmationSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertFalse(mock.updatedProgresses.isEmpty, "factionReveal 階段的 confirmation 應正常更新 progress")
    }

    func test_handleSubmission_confirmation_scoringPhase_isNotStale() async {
        ctx.phase = .scoring
        ctx.progress = GameProgress(required: ["p1"], completed: [])
        let submission = confirmationSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertFalse(mock.updatedProgresses.isEmpty, "scoring 階段的 confirmation 應正常更新 progress")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 3: 非 required 玩家閘門
    // ─────────────────────────────────────────────────────────────────

    func test_handleSubmission_nonRequiredPlayer_clearsAndSkips() async {
        ctx.phase = .drafting
        ctx.progress = GameProgress(required: ["p2"], completed: [])  // p1 不在 required
        let submission = draftSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertTrue(mock.clearedSubmissions.contains("p1"), "非 required 玩家的提交應被清除")
        XCTAssertTrue(mock.updatedProgresses.isEmpty, "非 required 玩家不應更新 progress")
    }

    func test_handleSubmission_nonRequiredPlayer_doesNotCacheSubmission() async {
        ctx.phase = .drafting
        ctx.progress = GameProgress(required: ["p2"], completed: [])
        let submission = draftSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertNil(sut.submissionCache["p1"], "非 required 玩家的提交不應被緩存")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 4: 一般路由（緩存 + 更新 progress）
    // ─────────────────────────────────────────────────────────────────

    func test_handleSubmission_validPlayer_cachesSubmission() async {
        ctx.phase = .drafting
        ctx.progress = GameProgress(required: ["p1", "p2"], completed: [])
        let submission = draftSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertNotNil(sut.submissionCache["p1"], "有效提交應被緩存")
        XCTAssertEqual(sut.submissionCache["p1"]?.type, .draftSelection)
    }

    func test_handleSubmission_validPlayer_updatesProgressWithCompletion() async {
        ctx.phase = .drafting
        ctx.progress = GameProgress(required: ["p1", "p2"], completed: [])
        let submission = draftSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertFalse(mock.updatedProgresses.isEmpty, "有效提交應更新 progress")
        let lastProgress = mock.updatedProgresses.last
        XCTAssertTrue(lastProgress?.completed.contains("p1") == true, "p1 應被標記為已完成")
    }

    func test_handleSubmission_twoPlayers_secondSubmission_marksSecondComplete() async {
        ctx.phase = .drafting

        // p1 先提交
        ctx.progress = GameProgress(required: ["p1", "p2"], completed: [])
        await sut.handleSubmission(playerId: "p1", submission: draftSubmission(playerId: "p1"))

        // 模擬 p1 完成後 context 更新
        ctx.progress = GameProgress(required: ["p1", "p2"], completed: ["p1"])

        // p2 提交
        await sut.handleSubmission(playerId: "p2", submission: draftSubmission(playerId: "p2"))

        let progressUpdates = mock.updatedProgresses
        XCTAssertGreaterThanOrEqual(progressUpdates.count, 2, "兩筆提交各應觸發一次 progress 更新")
        XCTAssertTrue(progressUpdates.last?.completed.contains("p2") == true)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 5: action.execution confirmation 路由
    // ─────────────────────────────────────────────────────────────────

    func test_handleSubmission_actionExecutionConfirmation_updatesProgress() async {
        ctx.phase = .action
        ctx.step = .execution
        ctx.progress = GameProgress(required: ["p1"], completed: [])
        let submission = confirmationSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertFalse(mock.updatedProgresses.isEmpty, "execution 確認應更新 progress")
        XCTAssertTrue(mock.updatedProgresses.last?.completed.contains("p1") == true)
    }

    func test_handleSubmission_actionExecutionConfirmation_clearsSubmission() async {
        ctx.phase = .action
        ctx.step = .execution
        ctx.progress = GameProgress(required: ["p1"], completed: [])
        let submission = confirmationSubmission(playerId: "p1")

        await sut.handleSubmission(playerId: "p1", submission: submission)

        XCTAssertTrue(mock.clearedSubmissions.contains("p1"), "execution 確認後應清除提交")
    }
}
