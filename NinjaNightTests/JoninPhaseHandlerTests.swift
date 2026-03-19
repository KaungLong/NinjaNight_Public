//
//  JoninPhaseHandlerTests.swift
//  NinjaNightTests
//
//  上忍擊殺決策流程測試 — 對應 spec/features/jonin_phase.feature
//  測試層：JoninPhaseHandler.handleSubmission（需 MockGameSyncService）
//
//  涵蓋：
//    - 擊殺決定（shouldKill = true）→ 設置 counterAttack 互動、更新 progress
//    - 擊殺決定（目標有/無反制牌）→ hasCounterCards 旗標正確
//    - 放過決定（shouldKill = false）→ 記錄 spared log、更新狀態
//    - 非 killDecision 提交 → 委派給 super（回傳 true）
//

import XCTest
@testable import NinjaNight

@MainActor
final class JoninPhaseHandlerTests: XCTestCase {

    private var sut: JoninPhaseHandler!
    private var mock: MockGameSyncService!

    override func setUp() async throws {
        try await super.setUp()
        sut = JoninPhaseHandler()
        mock = MockGameSyncService()
    }

    override func tearDown() async throws {
        sut = nil
        mock = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func makePlayer(
        id: String, name: String = "玩家",
        isAlive: Bool = true,
        hand: [NinjaCard] = []
    ) -> Player {
        Player(
            id: id, userId: "u_\(id)", displayName: name,
            isHost: false, isReady: true,
            factionCard: FactionCard(faction: .lotus, number: 1),
            hand: hand, isAlive: isAlive, honorPoints: 0, status: .waiting
        )
    }

    private func makeContext(players: [Player], cardNumber: Int = 3) -> PhaseContext {
        PhaseContext(
            syncService: mock,
            allPlayers: players,
            roundParticipantIds: players.map { $0.id },
            round: 1,
            subPhase: .jonin,
            currentExecution: CurrentExecution(
                playerId: players.first!.id,
                cardNumber: cardNumber,
                cardType: NinjaCardType.jonin.rawValue
            )
        )
    }

    private func killDecisionSubmission(
        actorId: String, targetId: String, shouldKill: Bool
    ) -> GameSubmission {
        GameSubmission(
            playerId: actorId,
            type: .killDecision,
            data: .killDecision(SubmissionData.KillDecisionData(
                shouldKill: shouldKill,
                targetId: targetId
            ))
        )
    }

    // MARK: - Rule: 擊殺決定（shouldKill = true）

    func test_handleSubmission_shouldKill_setsCounterAttackInteraction() async throws {
        let actor = makePlayer(id: "actor", name: "上忍使用者")
        let target = makePlayer(id: "target", name: "目標")
        mock.stubbedPlayerHands["target"] = []  // 無反制牌

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: true)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        // 驗證狀態更新含有 counterAttack PendingInteraction
        XCTAssertFalse(mock.updatedStates.isEmpty, "擊殺決定應更新 Firebase 狀態")
        let lastState = mock.updatedStates.last
        XCTAssertEqual(lastState?.pendingInteraction?.type, .counterAttack)
        XCTAssertEqual(lastState?.pendingInteraction?.fromPlayerId, "actor")
        XCTAssertEqual(lastState?.pendingInteraction?.toPlayerId, "target")
    }

    func test_handleSubmission_shouldKill_updatesProgressToRequireTarget() async throws {
        let actor = makePlayer(id: "actor")
        let target = makePlayer(id: "target")
        mock.stubbedPlayerHands["target"] = []

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: true)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        XCTAssertFalse(mock.updatedProgresses.isEmpty, "擊殺決定應更新 progress")
        let lastProgress = mock.updatedProgresses.last
        XCTAssertEqual(lastProgress?.required, ["target"], "進度應只需要目標確認")
    }

    func test_handleSubmission_shouldKill_clearsActorSubmission() async throws {
        let actor = makePlayer(id: "actor")
        let target = makePlayer(id: "target")
        mock.stubbedPlayerHands["target"] = []

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: true)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        XCTAssertTrue(mock.clearedSubmissions.contains("actor"), "應清除攻擊者的提交")
    }

    func test_handleSubmission_shouldKill_targetHasCounterCard_setsHasCounterCardsTrue() async throws {
        let actor = makePlayer(id: "actor")
        let reflector = NinjaCard(type: .reflector, number: 0)
        let target = makePlayer(id: "target", hand: [reflector])
        mock.stubbedPlayerHands["target"] = [reflector]

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: true)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        let interaction = mock.updatedStates.last?.pendingInteraction
        XCTAssertEqual(interaction?.data?["hasCounterCards"], "true", "目標有反制牌時應標記 true")
    }

    func test_handleSubmission_shouldKill_targetNoCounterCard_setsHasCounterCardsFalse() async throws {
        let actor = makePlayer(id: "actor")
        let target = makePlayer(id: "target")
        mock.stubbedPlayerHands["target"] = [NinjaCard(type: .spy, number: 1)]  // 非反制牌

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: true)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        let interaction = mock.updatedStates.last?.pendingInteraction
        XCTAssertEqual(interaction?.data?["hasCounterCards"], "false", "目標無反制牌時應標記 false")
    }

    func test_handleSubmission_shouldKill_interactionContainsCardNumber() async throws {
        let actor = makePlayer(id: "actor")
        let target = makePlayer(id: "target")
        mock.stubbedPlayerHands["target"] = []

        let context = makeContext(players: [actor, target], cardNumber: 5)
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: true)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        let interaction = mock.updatedStates.last?.pendingInteraction
        XCTAssertEqual(interaction?.data?["attackerCardNumber"], "5", "互動應攜帶卡號")
        XCTAssertEqual(interaction?.data?["attackerCardType"], "jonin")
    }

    // MARK: - Rule: 放過決定（shouldKill = false）

    func test_handleSubmission_spare_appendsSparedLog() async throws {
        let actor = makePlayer(id: "actor", name: "上忍使用者")
        let target = makePlayer(id: "target", name: "被放過者")

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: false)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        XCTAssertGreaterThanOrEqual(mock.appendedLogs.count, 1, "放過決定應記錄日誌")
    }

    func test_handleSubmission_spare_updatesStateWithSpareAnnouncement() async throws {
        let actor = makePlayer(id: "actor")
        let target = makePlayer(id: "target")

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: false)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        XCTAssertFalse(mock.updatedStates.isEmpty, "放過決定應更新狀態")
        let lastState = mock.updatedStates.last
        XCTAssertNil(lastState?.pendingInteraction, "放過決定不應設置 PendingInteraction")
        XCTAssertNotNil(lastState?.effectAnnouncement, "放過決定應設置 effectAnnouncement")
        XCTAssertTrue(lastState?.effectAnnouncement?.isSpare == true, "effectAnnouncement 應標記為 isSpare")
    }

    func test_handleSubmission_spare_doesNotUpdateProgress() async throws {
        let actor = makePlayer(id: "actor")
        let target = makePlayer(id: "target")

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: false)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        XCTAssertTrue(mock.updatedProgresses.isEmpty, "放過決定不應單獨更新 progress（由外部控制）")
    }

    func test_handleSubmission_spare_clearsActorSubmission() async throws {
        let actor = makePlayer(id: "actor")
        let target = makePlayer(id: "target")

        let context = makeContext(players: [actor, target])
        let submission = killDecisionSubmission(actorId: "actor", targetId: "target", shouldKill: false)

        let _ = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        XCTAssertTrue(mock.clearedSubmissions.contains("actor"), "應清除攻擊者的提交")
    }

    // MARK: - Rule: 非 killDecision 提交委派給 super

    func test_handleSubmission_nonKillDecision_returnsTrue() async throws {
        let actor = makePlayer(id: "actor")
        let context = makeContext(players: [actor])
        let submission = GameSubmission(
            playerId: "actor",
            type: .confirmation,
            data: .confirm(confirmed: true)
        )

        let result = try await sut.handleSubmission(playerId: "actor", submission: submission, context: context)

        XCTAssertTrue(result, "非 killDecision 提交應委派 super 回傳 true")
    }
}
