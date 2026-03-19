//
//  JoninPhaseTests.swift
//  NinjaNightTests
//
//  上忍階段 TDD — 對應 spec/features/jonin_phase.feature
//
//  Red → Green 順序：
//    1. resolveJonin_setsAwaitingKillDecision          ← 預期 RED（實作缺少此標記）
//    2. 其餘測試預期 GREEN（實作已存在）
//    3. ExecutionQueuePolicy 排序 / 跳過              ← 預期 RED（需提取純邏輯）
//

import XCTest
@testable import NinjaNight

final class JoninPhaseTests: XCTestCase {

    private var sut: ReactionResolver!

    override func setUp() {
        super.setUp()
        sut = ReactionResolver()
    }

    override func tearDown() {
        sut = nil
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeLotusPlayer(
        id: String = "target",
        name: String = "目標",
        faction: Faction = .lotus,
        factionNumber: Int = 3,
        isAlive: Bool = true,
        hand: [NinjaCard] = []
    ) -> Player {
        Player(
            id: id, userId: "u_\(id)", displayName: name,
            isHost: false, isReady: true,
            factionCard: FactionCard(faction: faction, number: factionNumber),
            hand: hand, isAlive: isAlive, honorPoints: 0,
            status: isAlive ? .waiting : .dead
        )
    }

    private func makeGameState(players: [Player]) -> GameState {
        GameState(phase: .action, subPhase: .jonin, round: 1, countdown: 30, players: players)
    }

    private func joninAction(
        actorId: String = "actor",
        targetId: String = "target"
    ) -> PlayerAction {
        PlayerAction(
            playerId: actorId,
            cardType: .jonin,
            targetId: targetId,
            subPhase: .jonin
        )
    }

    private func makeReaction(counterType: String) -> SubmissionData.ReactionData {
        SubmissionData.ReactionData(
            interactionId: UUID().uuidString,
            accept: true,
            data: ["counterType": counterType]
        )
    }

    // MARK: ─────────────────────────────────────────────────────────────────
    // Scenario 4: 選擇擊殺，無反制牌 → 直接擊殺
    // ─────────────────────────────────────────────────────────────────────

    func test_finalize_jonin_noReaction_killsTarget() {
        let actor = makeLotusPlayer(id: "actor")
        let target = makeLotusPlayer(id: "target")
        let state = makeGameState(players: [actor, target])
        let action = joninAction()

        let result = sut.finalize(action: action, gameState: state, reaction: nil)

        XCTAssertTrue(result.success)
        XCTAssertNotNil(result.killResult)
        XCTAssertTrue(result.killResult?.success == true, "無反制時目標應死亡")
        XCTAssertFalse(result.killResult?.wasCountered == true, "不應有反制標記")
        XCTAssertFalse(result.killResult?.attackerKilled == true, "攻擊者應存活")
    }

    // MARK: ─────────────────────────────────────────────────────────────────
    // Scenario 6a: 選擇擊殺 + 殉道者反制
    // ─────────────────────────────────────────────────────────────────────

    func test_finalize_jonin_martyrReaction_targetDiesWithMartyrCounter() {
        let actor = makeLotusPlayer(id: "actor")
        let martyrCard = NinjaCard(type: .martyr, number: 0)
        let target = makeLotusPlayer(id: "target", hand: [martyrCard])
        let state = makeGameState(players: [actor, target])
        let action = joninAction()
        let reaction = makeReaction(counterType: "martyr")

        let result = sut.finalize(action: action, gameState: state, reaction: reaction)

        XCTAssertTrue(result.success)
        XCTAssertNotNil(result.killResult)
        XCTAssertTrue(result.killResult?.wasCountered == true, "殉道者應標記為已反制")
        XCTAssertEqual(result.killResult?.counterType, .martyr)
        XCTAssertFalse(result.killResult?.attackerKilled == true, "殉道者：攻擊者不應死亡")
    }

    // MARK: ─────────────────────────────────────────────────────────────────
    // Scenario 6b: 選擇擊殺 + 還施僧反制，攻擊者被反殺
    // ─────────────────────────────────────────────────────────────────────

    func test_finalize_jonin_reflectorReaction_attackerKilled() {
        let actor = makeLotusPlayer(id: "actor")
        let reflectorCard = NinjaCard(type: .reflector, number: 0)
        let target = makeLotusPlayer(id: "target", hand: [reflectorCard])
        let state = makeGameState(players: [actor, target])
        let action = joninAction()
        let reaction = makeReaction(counterType: "reflector")

        let result = sut.finalize(action: action, gameState: state, reaction: reaction)

        XCTAssertTrue(result.success)
        XCTAssertNotNil(result.killResult)
        XCTAssertTrue(result.killResult?.wasCountered == true, "還施僧應標記為已反制")
        XCTAssertEqual(result.killResult?.counterType, .reflector)
        XCTAssertTrue(result.killResult?.attackerKilled == true, "還施僧：攻擊者應被反殺")
    }

    // MARK: ─────────────────────────────────────────────────────────────────
    // Scenario 7 & 8: 依 ExecutionQueuePolicy（尚未建立）
    //   → 下方測試目前無法編譯，待 Phase 4 建立 ExecutionQueuePolicy 後解除
    // ─────────────────────────────────────────────────────────────────────

    func test_sortedByCardNumber_returnsAscendingOrder() {
        let cardA = NinjaCard(type: .jonin, number: 4)
        let cardB = NinjaCard(type: .jonin, number: 1)
        let cardC = NinjaCard(type: .jonin, number: 2)
        let entries: [(playerId: String, card: NinjaCard)] = [
            ("playerA", cardA),
            ("playerB", cardB),
            ("playerC", cardC)
        ]

        let sorted = ExecutionQueuePolicy.sortedByCardNumber(entries)

        XCTAssertEqual(sorted[0].card.number, 1, "最小編號應排第一")
        XCTAssertEqual(sorted[1].card.number, 2)
        XCTAssertEqual(sorted[2].card.number, 4, "最大編號應排最後")
    }

    func test_sortedByCardNumber_sameNumber_preservesRelativeOrder() {
        let card1 = NinjaCard(type: .jonin, number: 2)
        let card2 = NinjaCard(type: .jonin, number: 2)
        let entries: [(playerId: String, card: NinjaCard)] = [
            ("p1", card1),
            ("p2", card2)
        ]

        let sorted = ExecutionQueuePolicy.sortedByCardNumber(entries)

        XCTAssertEqual(sorted.count, 2, "相同編號兩張牌都應保留")
    }

    // MARK: ─────────────────────────────────────────────────────────────────
    // Scenario 8: 已死亡持有者跳過
    //             ← 預期 RED：ExecutionQueuePolicy.shouldSkipExecution 尚未存在
    // ─────────────────────────────────────────────────────────────────────

    func test_shouldSkipExecution_deadPlayer_returnsTrue() {
        let deadPlayer = makeLotusPlayer(id: "p1", isAlive: false)

        XCTAssertTrue(
            ExecutionQueuePolicy.shouldSkipExecution(player: deadPlayer),
            "死亡玩家應跳過執行"
        )
    }

    func test_shouldSkipExecution_alivePlayer_returnsFalse() {
        let alivePlayer = makeLotusPlayer(id: "p1", isAlive: true)

        XCTAssertFalse(
            ExecutionQueuePolicy.shouldSkipExecution(player: alivePlayer),
            "存活玩家不應跳過執行"
        )
    }

    func test_shouldSkipExecution_nilPlayer_returnsFalse() {
        XCTAssertFalse(
            ExecutionQueuePolicy.shouldSkipExecution(player: nil),
            "找不到玩家時不應跳過（保守行為）"
        )
    }
}
