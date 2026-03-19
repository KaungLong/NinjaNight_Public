//
//  TricksterExecutorTests.swift
//  NinjaNightTests
//
//  騙徒執行器非同步效果測試 — 對應 spec/features/trickster_effects.feature
//  測試層：TricksterExecutor.execute（需 MockGameSyncService，含 Firebase 副作用驗證）
//
//  注意：純同步結果建構已由 TricksterEffectTests.swift 涵蓋。
//  本檔專注於：Firebase 呼叫是否正確執行、邊界條件、PendingInteraction 內容
//

import XCTest
@testable import NinjaNight

@MainActor
final class TricksterExecutorTests: XCTestCase {

    // MARK: - Helpers

    private func makePlayer(
        id: String, name: String = "玩家",
        faction: Faction = .lotus, factionNumber: Int = 1,
        hand: [NinjaCard] = [],
        isAlive: Bool = true
    ) -> Player {
        Player(
            id: id, userId: "u_\(id)", displayName: name,
            isHost: false, isReady: true,
            factionCard: FactionCard(faction: faction, number: factionNumber),
            hand: hand, isAlive: isAlive, honorPoints: 0, status: .waiting
        )
    }

    private func tricksterCard(number: Int) -> NinjaCard {
        NinjaCard(type: .trickster, number: number)
    }

    private func makeContext(
        syncService: MockGameSyncService,
        players: [Player]
    ) -> PhaseContext {
        PhaseContext(
            syncService: syncService,
            allPlayers: players,
            roundParticipantIds: players.map { $0.id },
            round: 1,
            subPhase: .trickster
        )
    }

    // MARK: - Rule: 6 號 裁判（Judge）

    func test_execute_judge_killsTargetAndAppendsLogs() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "judge", name: "裁判持有者", faction: .lotus, factionNumber: 1)
        let target = makePlayer(id: "target", name: "目標")

        mock.stubbedPlayerFactions["judge"] = PlayerFaction(type: "lotus", number: 1)
        mock.stubbedRevealedFactionText["judge"] = "蓮花1號"

        let context = makeContext(syncService: mock, players: [actor, target])
        let card = tricksterCard(number: 6)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "judge", targetId: "target", context: context
        )

        XCTAssertTrue(result.success)
        XCTAssertEqual(result.tricksterEffect, .judge)
        XCTAssertNotNil(result.killResult)
        XCTAssertTrue(result.killResult?.success ?? false)
        XCTAssertFalse(result.killResult?.wasCountered ?? true, "裁判無視反制")

        // 驗證 Firebase 呼叫
        XCTAssertEqual(mock.updatePlayerAliveCallArgs.count, 1)
        XCTAssertEqual(mock.updatePlayerAliveCallArgs.first?.id, "target")
        XCTAssertEqual(mock.updatePlayerAliveCallArgs.first?.isAlive, false)

        // 驗證日誌（揭示流派 + 擊殺）
        XCTAssertGreaterThanOrEqual(mock.appendedLogs.count, 2, "裁判應記錄至少 2 條日誌")
    }

    func test_execute_judge_emptyTarget_returnsFailure() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "judge", name: "裁判持有者")

        mock.stubbedPlayerFactions["judge"] = PlayerFaction(type: "lotus", number: 1)
        mock.stubbedRevealedFactionText["judge"] = "蓮花1號"

        let context = makeContext(syncService: mock, players: [actor])
        let card = tricksterCard(number: 6)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "judge", targetId: "", context: context
        )

        XCTAssertFalse(result.success, "無目標時裁判應回傳失敗")
        XCTAssertTrue(mock.updatePlayerAliveCallArgs.isEmpty, "無目標時不應呼叫 updatePlayerAlive")
    }

    // MARK: - Rule: 3 號 搗蛋鬼（Troublemaker）

    func test_execute_troublemaker_returnsPendingInteraction() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "troublemaker", name: "搗蛋鬼持有者")
        let target = makePlayer(id: "target", name: "目標", faction: .crane, factionNumber: 2)

        mock.stubbedPlayerFactionInfo["target"] = (type: .crane, number: 2, displayText: "仙鶴2號")

        let context = makeContext(syncService: mock, players: [actor, target])
        let card = tricksterCard(number: 3)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "troublemaker", targetId: "target", context: context
        )

        XCTAssertTrue(result.success)
        XCTAssertEqual(result.tricksterEffect, .troublemaker)
        XCTAssertNotNil(result.pendingInteraction, "搗蛋鬼應產生等待互動")
        XCTAssertEqual(result.pendingInteraction?.type, .confirmReveal)
        XCTAssertEqual(result.pendingInteraction?.fromPlayerId, "troublemaker")
        XCTAssertEqual(result.pendingInteraction?.data?["targetId"], "target")
        XCTAssertEqual(result.pendingInteraction?.data?["factionType"], "crane")

        // 驗證查看日誌
        XCTAssertGreaterThanOrEqual(mock.appendedLogs.count, 1)
    }

    func test_execute_troublemaker_emptyTarget_returnsFailure() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "troublemaker", name: "搗蛋鬼持有者")

        let context = makeContext(syncService: mock, players: [actor])
        let card = tricksterCard(number: 3)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "troublemaker", targetId: "", context: context
        )

        XCTAssertFalse(result.success)
    }

    // MARK: - Rule: 5 號 竊賊（Thief）

    func test_execute_thief_withTarget_transfersToken() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "thief", name: "竊賊持有者")
        let target = makePlayer(id: "target", name: "目標")

        mock.stubbedRevealedFactionText["thief"] = "蓮花1號"
        let stolenToken = HonorToken(value: .two)
        mock.stubbedTransferredToken = stolenToken

        let context = makeContext(syncService: mock, players: [actor, target])
        let card = tricksterCard(number: 5)

        let _ = try await TricksterExecutor.execute(
            card: card, playerId: "thief", targetId: "target", context: context
        )

        XCTAssertEqual(mock.transferHonorTokenCallArgs.count, 1)
        XCTAssertEqual(mock.transferHonorTokenCallArgs.first?.from, "target")
        XCTAssertEqual(mock.transferHonorTokenCallArgs.first?.to, "thief")

        // 成功偷取應有 3 條日誌（揭示 + 偷取公開 + 竊賊私訊 + 受害者私訊）
        XCTAssertGreaterThanOrEqual(mock.appendedLogs.count, 3)
    }

    func test_execute_thief_noTarget_skipsTransfer() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "thief", name: "竊賊持有者")

        mock.stubbedRevealedFactionText["thief"] = "蓮花1號"

        let context = makeContext(syncService: mock, players: [actor])
        let card = tricksterCard(number: 5)

        let _ = try await TricksterExecutor.execute(
            card: card, playerId: "thief", targetId: "", context: context
        )

        XCTAssertTrue(mock.transferHonorTokenCallArgs.isEmpty, "無目標時不應轉移標記")
        XCTAssertGreaterThanOrEqual(mock.appendedLogs.count, 1, "仍應記錄揭示日誌")
    }

    func test_execute_thief_targetHasNoTokens_logsFailure() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "thief", name: "竊賊持有者")
        let target = makePlayer(id: "target", name: "無標記者")

        mock.stubbedRevealedFactionText["thief"] = "蓮花1號"
        mock.stubbedTransferredToken = nil  // 目標無標記

        let context = makeContext(syncService: mock, players: [actor, target])
        let card = tricksterCard(number: 5)

        let _ = try await TricksterExecutor.execute(
            card: card, playerId: "thief", targetId: "target", context: context
        )

        XCTAssertEqual(mock.transferHonorTokenCallArgs.count, 1, "嘗試轉移但應失敗")
        // 失敗時只有揭示 + 偷取失敗公開，共 2 條
        XCTAssertGreaterThanOrEqual(mock.appendedLogs.count, 2)
    }

    // MARK: - Rule: 4 號 靈魂商販（SoulTrader）

    func test_execute_soulTrader_targetHasTokens_returnsSoulTraderChoiceInteraction() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "trader", name: "靈魂商販持有者")
        let target = makePlayer(id: "target", name: "目標")

        mock.stubbedPlayerTokens["target"] = [HonorToken(value: .two)]

        let context = makeContext(syncService: mock, players: [actor, target])
        let card = tricksterCard(number: 4)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "trader", targetId: "target", context: context
        )

        XCTAssertTrue(result.success)
        XCTAssertEqual(result.tricksterEffect, .soulTrader)
        XCTAssertNotNil(result.pendingInteraction)
        XCTAssertEqual(result.pendingInteraction?.type, .soulTraderChoice)
        XCTAssertEqual(result.pendingInteraction?.data?["targetHasTokens"], "true")
    }

    func test_execute_soulTrader_targetHasNoTokens_showsLimitedChoice() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "trader", name: "靈魂商販持有者")
        let target = makePlayer(id: "target", name: "無標記目標")

        mock.stubbedPlayerTokens["target"] = []

        let context = makeContext(syncService: mock, players: [actor, target])
        let card = tricksterCard(number: 4)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "trader", targetId: "target", context: context
        )

        XCTAssertTrue(result.success)
        XCTAssertEqual(result.pendingInteraction?.data?["targetHasTokens"], "false", "無標記時應標記 false")
    }

    func test_execute_soulTrader_emptyTarget_returnsFailure() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "trader")

        let context = makeContext(syncService: mock, players: [actor])
        let card = tricksterCard(number: 4)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "trader", targetId: "", context: context
        )

        XCTAssertFalse(result.success)
    }

    // MARK: - Rule: 1 號 百變者（Shapeshifter）

    func test_execute_shapeshifter_marksBothTargets() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "shifter", name: "百變者持有者")
        let target1 = makePlayer(id: "t1", name: "目標1", faction: .lotus, factionNumber: 1)
        let target2 = makePlayer(id: "t2", name: "目標2", faction: .crane, factionNumber: 2)

        mock.stubbedPlayerFactionInfo["t1"] = (type: .lotus, number: 1, displayText: "蓮花1號")
        mock.stubbedPlayerFactionInfo["t2"] = (type: .crane, number: 2, displayText: "仙鶴2號")

        let context = makeContext(syncService: mock, players: [actor, target1, target2])
        let card = tricksterCard(number: 1)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "shifter", targetId: "t1",
            secondTargetId: "t2", context: context
        )

        XCTAssertTrue(result.success)
        XCTAssertEqual(result.tricksterEffect, .shapeshifter)
        XCTAssertNotNil(result.pendingInteraction)
        XCTAssertEqual(result.pendingInteraction?.type, .shapeshifterConfirm)
        XCTAssertEqual(result.pendingInteraction?.data?["target1Id"], "t1")
        XCTAssertEqual(result.pendingInteraction?.data?["target2Id"], "t2")

        // 驗證兩人都被標記
        XCTAssertTrue(mock.markAsShapeshifterTargetCallArgs.contains("t1"))
        XCTAssertTrue(mock.markAsShapeshifterTargetCallArgs.contains("t2"))
    }

    func test_execute_shapeshifter_missingSecondTarget_returnsFailure() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "shifter")
        let target1 = makePlayer(id: "t1")

        mock.stubbedPlayerFactionInfo["t1"] = (type: .lotus, number: 1, displayText: "蓮花1號")

        let context = makeContext(syncService: mock, players: [actor, target1])
        let card = tricksterCard(number: 1)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "shifter", targetId: "t1",
            secondTargetId: nil, context: context
        )

        XCTAssertFalse(result.success, "缺少第二目標時百變者應失敗")
    }

    // MARK: - Rule: 2 號 掘墓人（Gravedigger）

    func test_execute_gravedigger_withCards_returnsPendingInteractionWithCards() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "digger", name: "掘墓人持有者")
        let card1 = NinjaCard(type: .blindAssassin, number: 1)
        let card2 = NinjaCard(type: .spy, number: 2)
        let gravediggerCard = NinjaCard(type: .trickster, number: 2) // 掘墓人本身，應被過濾
        mock.stubbedDiscardPile = [card1, card2, gravediggerCard]

        let context = makeContext(syncService: mock, players: [actor])
        let execCard = tricksterCard(number: 2)

        let result = try await TricksterExecutor.execute(
            card: execCard, playerId: "digger", targetId: "", context: context
        )

        XCTAssertTrue(result.success)
        XCTAssertEqual(result.tricksterEffect, .gravedigger)
        XCTAssertNotNil(result.pendingInteraction)
        XCTAssertEqual(result.pendingInteraction?.type, .gravediggerChoice)
        XCTAssertEqual(mock.setPendingInteractionCallArgs.count, 1)
        XCTAssertGreaterThanOrEqual(mock.appendedLogs.count, 1)
    }

    func test_execute_gravedigger_emptyDiscardPile_returnsFailure() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "digger", name: "掘墓人持有者")
        mock.stubbedDiscardPile = []

        let context = makeContext(syncService: mock, players: [actor])
        let card = tricksterCard(number: 2)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "digger", targetId: "", context: context
        )

        XCTAssertFalse(result.success, "棄牌堆為空時掘墓人效果無效")
        XCTAssertTrue(mock.setPendingInteractionCallArgs.isEmpty, "無效時不應設定 PendingInteraction")
    }

    func test_execute_gravedigger_onlyGravediggerInPile_returnsFailure() async throws {
        let mock = MockGameSyncService()
        let actor = makePlayer(id: "digger")
        // 棄牌堆只有掘墓人自身，過濾後為空
        mock.stubbedDiscardPile = [NinjaCard(type: .trickster, number: 2)]

        let context = makeContext(syncService: mock, players: [actor])
        let card = tricksterCard(number: 2)

        let result = try await TricksterExecutor.execute(
            card: card, playerId: "digger", targetId: "", context: context
        )

        XCTAssertFalse(result.success, "棄牌堆過濾後為空時效果無效")
    }
}
