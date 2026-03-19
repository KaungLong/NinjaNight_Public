//
//  TricksterEffectTests.swift
//  NinjaNightTests
//
//  騙徒效果計算測試 — 對應 spec/features/trickster_effects.feature
//  測試層：TricksterExecutor.buildTricksterResult（純同步邏輯，無 Firebase 依賴）
//
//  注意：async Firebase 效果（實際交換、擊殺寫入等）屬於整合測試範疇，不在此涵蓋。
//

import XCTest
@testable import NinjaNight

final class TricksterEffectTests: XCTestCase {

    // MARK: - Helpers

    private func makePlayer(
        id: String, name: String = "玩家",
        faction: Faction = .lotus, factionNumber: Int = 1,
        hand: [NinjaCard] = []
    ) -> Player {
        Player(
            id: id, userId: "u_\(id)", displayName: name,
            isHost: false, isReady: true,
            factionCard: FactionCard(faction: faction, number: factionNumber),
            hand: hand, isAlive: true, honorPoints: 0, status: .waiting
        )
    }

    private func tricksterCard(number: Int) -> NinjaCard {
        NinjaCard(type: .trickster, number: number)
    }

    // MARK: - Guard Cases

    func test_buildTricksterResult_unknownActor_returnsNil() {
        let card = tricksterCard(number: 1)
        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "ghost", targetId: "", players: []
        )
        XCTAssertNil(result, "找不到 actor 時應回傳 nil")
    }

    func test_buildTricksterResult_invalidCardNumber_returnsNil() {
        let actor = makePlayer(id: "actor")
        let card = tricksterCard(number: 99) // 不存在的效果編號
        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "actor", targetId: "", players: [actor]
        )
        XCTAssertNil(result, "無效騙徒編號應回傳 nil")
    }

    // MARK: - Rule: 1 號 百變者（Shapeshifter）

    func test_buildTricksterResult_shapeshifter_setsEffect() {
        let actor  = makePlayer(id: "actor", name: "百變者持有者")
        let target = makePlayer(id: "t1")
        let card   = tricksterCard(number: 1)

        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "actor", targetId: "t1", players: [actor, target]
        )

        XCTAssertNotNil(result)
        XCTAssertTrue(result?.success ?? false)
        XCTAssertEqual(result?.tricksterEffect, .shapeshifter)
    }

    // MARK: - Rule: 2 號 掘墓人（Gravedigger）

    func test_buildTricksterResult_gravedigger_setsEffect() {
        let actor = makePlayer(id: "actor", name: "掘墓人持有者")
        let card  = tricksterCard(number: 2)

        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "actor", targetId: "", players: [actor]
        )

        XCTAssertNotNil(result)
        XCTAssertTrue(result?.success ?? false)
        XCTAssertEqual(result?.tricksterEffect, .gravedigger)
    }

    // MARK: - Rule: 3 號 搗蛋鬼（Troublemaker）

    func test_buildTricksterResult_troublemaker_setsRevealedInfoWithTarget() {
        let actor  = makePlayer(id: "actor")
        let target = makePlayer(id: "target", faction: .lotus, factionNumber: 3)
        let card   = tricksterCard(number: 3)

        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "actor", targetId: "target", players: [actor, target]
        )

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.tricksterEffect, .troublemaker)
        XCTAssertEqual(result?.revealedInfo?.targetId, "target", "搗蛋鬼應揭示目標的流派牌")
        XCTAssertEqual(result?.revealedInfo?.factionCard?.faction, .lotus)
        XCTAssertEqual(result?.revealedInfo?.factionCard?.number, 3)
    }

    // MARK: - Rule: 4 號 靈魂商販（SoulTrader）

    func test_buildTricksterResult_soulTrader_setsRevealedInfoWithTarget() {
        let actor  = makePlayer(id: "actor")
        let target = makePlayer(id: "target", faction: .crane, factionNumber: 2)
        let card   = tricksterCard(number: 4)

        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "actor", targetId: "target", players: [actor, target]
        )

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.tricksterEffect, .soulTrader)
        XCTAssertEqual(result?.revealedInfo?.targetId, "target", "靈魂商販應揭示目標的流派牌")
    }

    // MARK: - Rule: 5 號 竊賊（Thief）

    func test_buildTricksterResult_thief_selfReveal() {
        let actor = makePlayer(id: "actor", name: "竊賊持有者", faction: .lotus, factionNumber: 5)
        let card  = tricksterCard(number: 5)

        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "actor", targetId: "", players: [actor]
        )

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.tricksterEffect, .thief)
        XCTAssertEqual(result?.revealedInfo?.targetId, "actor", "竊賊應揭示 actor 自己的流派牌")
        XCTAssertEqual(result?.revealedInfo?.factionCard?.faction, .lotus)
    }

    // MARK: - Rule: 6 號 裁判（Judge）

    func test_buildTricksterResult_judge_killsTargetWithoutCounter() {
        // trickster_effects.feature — Rule: 6 號 裁判
        // Scenario: 裁判揭示自己的流派牌並擊殺目標，不觸發反制判定
        let actor  = makePlayer(id: "actor", name: "裁判持有者", faction: .crane, factionNumber: 1)
        let reflectorCard = NinjaCard(type: .reflector, number: 0)
        let target = makePlayer(id: "target", hand: [reflectorCard])
        let card   = tricksterCard(number: 6)

        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "actor", targetId: "target", players: [actor, target]
        )

        XCTAssertNotNil(result)
        XCTAssertTrue(result?.success ?? false)
        XCTAssertEqual(result?.tricksterEffect, .judge)
        XCTAssertEqual(result?.revealedInfo?.targetId, "actor", "裁判應揭示 actor 自己的流派牌")
        XCTAssertNotNil(result?.killResult, "裁判應產生 killResult")
        XCTAssertTrue(result?.killResult?.success ?? false, "目標應死亡")
        XCTAssertFalse(result?.killResult?.wasCountered ?? true, "裁判無視反制，不標記為 wasCountered")
    }

    func test_buildTricksterResult_judge_noTarget_noKillResult() {
        let actor = makePlayer(id: "actor")
        let card  = tricksterCard(number: 6)

        let result = TricksterExecutor.buildTricksterResult(
            card: card, playerId: "actor", targetId: "", players: [actor]
        )

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.tricksterEffect, .judge)
        XCTAssertNil(result?.killResult, "沒有有效目標時不應產生 killResult")
    }
}
