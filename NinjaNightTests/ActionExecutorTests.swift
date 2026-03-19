//
//  ActionExecutorTests.swift
//  NinjaNightTests
//
//  ActionExecutor 三大效果單元測試
//  測試層：ActionExecutor.executeSpy / executeHermit / executeAssassin
//  策略：注入 MockGameSyncService 至 PhaseContext，驗證回傳的 ActionResult
//
//  涵蓋：
//    Spy:
//      1. revealedInfo 含正確 targetId 與流派牌
//      2. ninjaCard 為 nil（密探只看流派牌）
//      3. success = true
//      4. 無 pendingInteraction
//    Hermit:
//      5. revealedInfo 含流派牌與手牌中的忍者牌
//      6. 目標手牌為空時 ninjaCard 為 nil
//      7. 目標手牌有多張時 ninjaCard 是其中一張
//      8. success = true
//    Assassin:
//      9. 目標有反制牌 → hasCounterCards = "true"
//     10. 目標無反制牌 → hasCounterCards = "false"
//     11. pendingInteraction.type = .counterAttack
//     12. fromPlayerId = 攻擊者，toPlayerId = 目標
//     13. attackerCardType = "blindAssassin"
//     14. attackerCardNumber 與 card.number 一致
//     15. success = true
//

import XCTest
@testable import NinjaNight

@MainActor
final class ActionExecutorTests: XCTestCase {

    private var sut: ActionExecutor!
    private var mock: MockGameSyncService!

    override func setUp() async throws {
        try await super.setUp()
        sut = ActionExecutor()
        mock = MockGameSyncService()
    }

    override func tearDown() async throws {
        sut = nil
        mock = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func makeContext(players: [Player] = []) -> PhaseContext {
        PhaseContext(
            syncService: mock,
            allPlayers: players,
            roundParticipantIds: players.map { $0.id },
            round: 1,
            subPhase: .spy
        )
    }

    private func stubFaction(_ faction: String, number: Int = 1, for playerId: String) {
        mock.stubbedPlayerFactions[playerId] = PlayerFaction(type: faction, number: number)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Spy
    // ─────────────────────────────────────────────────────────────────

    func test_executeSpy_revealedInfo_containsCorrectTargetId() async throws {
        stubFaction("lotus", number: 2, for: "target")
        let card = NinjaCard.mock(type: .spy, number: 1)

        let result = try await sut.executeSpy(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertEqual(result.revealedInfo?.targetId, "target")
    }

    func test_executeSpy_revealedInfo_factionMatchesStub() async throws {
        stubFaction("crane", number: 3, for: "target")
        let card = NinjaCard.mock(type: .spy, number: 2)

        let result = try await sut.executeSpy(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertEqual(result.revealedInfo?.factionCard?.faction, .crane)
        XCTAssertEqual(result.revealedInfo?.factionCard?.number, 3)
    }

    func test_executeSpy_ninjaCard_isNil() async throws {
        stubFaction("lotus", for: "target")
        let card = NinjaCard.mock(type: .spy, number: 1)

        let result = try await sut.executeSpy(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertNil(result.revealedInfo?.ninjaCard, "密探不揭示忍者牌")
    }

    func test_executeSpy_success_isTrue() async throws {
        stubFaction("lotus", for: "target")
        let result = try await sut.executeSpy(
            card: NinjaCard.mock(type: .spy, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )
        XCTAssertTrue(result.success)
    }

    func test_executeSpy_noPendingInteraction() async throws {
        stubFaction("lotus", for: "target")
        let result = try await sut.executeSpy(
            card: NinjaCard.mock(type: .spy, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )
        XCTAssertNil(result.pendingInteraction)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Hermit
    // ─────────────────────────────────────────────────────────────────

    func test_executeHermit_revealedInfo_containsFactionCard() async throws {
        stubFaction("lotus", number: 1, for: "target")
        mock.stubbedPlayerHands["target"] = [NinjaCard.mock(type: .spy, number: 2)]
        let card = NinjaCard.mock(type: .hermit, number: 1)

        let result = try await sut.executeHermit(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertEqual(result.revealedInfo?.factionCard?.faction, .lotus)
    }

    func test_executeHermit_emptyHand_ninjaCardIsNil() async throws {
        stubFaction("lotus", for: "target")
        mock.stubbedPlayerHands["target"] = []

        let result = try await sut.executeHermit(
            card: NinjaCard.mock(type: .hermit, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertNil(result.revealedInfo?.ninjaCard, "目標手牌為空時 ninjaCard 應為 nil")
    }

    func test_executeHermit_nonEmptyHand_ninjaCardIsFromHand() async throws {
        stubFaction("lotus", for: "target")
        let handCard = NinjaCard.mock(type: .blindAssassin, number: 3)
        mock.stubbedPlayerHands["target"] = [handCard]

        let result = try await sut.executeHermit(
            card: NinjaCard.mock(type: .hermit, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertNotNil(result.revealedInfo?.ninjaCard, "目標有手牌時應揭示一張")
        XCTAssertEqual(result.revealedInfo?.ninjaCard?.type, .blindAssassin)
    }

    func test_executeHermit_multipleCardsInHand_ninjaCardIsOneOfThem() async throws {
        stubFaction("crane", for: "target")
        let cards = [
            NinjaCard.mock(type: .spy, number: 1),
            NinjaCard.mock(type: .jonin, number: 4),
            NinjaCard.mock(type: .hermit, number: 2)
        ]
        mock.stubbedPlayerHands["target"] = cards

        let result = try await sut.executeHermit(
            card: NinjaCard.mock(type: .hermit, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )

        let revealed = result.revealedInfo?.ninjaCard
        XCTAssertNotNil(revealed)
        XCTAssertTrue(cards.contains(where: { $0.id == revealed!.id }),
                      "揭示的忍者牌應屬於目標手牌")
    }

    func test_executeHermit_success_isTrue() async throws {
        stubFaction("lotus", for: "target")
        mock.stubbedPlayerHands["target"] = []

        let result = try await sut.executeHermit(
            card: NinjaCard.mock(type: .hermit, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )
        XCTAssertTrue(result.success)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Assassin
    // ─────────────────────────────────────────────────────────────────

    func test_executeAssassin_targetHasCounterCard_flagIsTrue() async throws {
        mock.stubbedPlayerHands["target"] = [NinjaCard.mock(type: .martyr, number: 0)]
        let card = NinjaCard.mock(type: .blindAssassin, number: 2)

        let result = try await sut.executeAssassin(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertEqual(result.pendingInteraction?.data?["hasCounterCards"], "true",
                       "目標有反制牌時 hasCounterCards 應為 true")
    }

    func test_executeAssassin_targetHasNoCounterCard_flagIsFalse() async throws {
        mock.stubbedPlayerHands["target"] = [NinjaCard.mock(type: .spy, number: 1)]
        let card = NinjaCard.mock(type: .blindAssassin, number: 1)

        let result = try await sut.executeAssassin(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertEqual(result.pendingInteraction?.data?["hasCounterCards"], "false",
                       "目標無反制牌時 hasCounterCards 應為 false")
    }

    func test_executeAssassin_emptyHand_flagIsFalse() async throws {
        mock.stubbedPlayerHands["target"] = []
        let card = NinjaCard.mock(type: .blindAssassin, number: 3)

        let result = try await sut.executeAssassin(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertEqual(result.pendingInteraction?.data?["hasCounterCards"], "false")
    }

    func test_executeAssassin_reflectorCard_alsoCountsAsCounter() async throws {
        mock.stubbedPlayerHands["target"] = [NinjaCard.mock(type: .reflector, number: 0)]
        let card = NinjaCard.mock(type: .blindAssassin, number: 1)

        let result = try await sut.executeAssassin(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertEqual(result.pendingInteraction?.data?["hasCounterCards"], "true",
                       "還施僧也是反制牌，應標記 true")
    }

    func test_executeAssassin_pendingInteraction_typeIsCounterAttack() async throws {
        mock.stubbedPlayerHands["target"] = []
        let result = try await sut.executeAssassin(
            card: NinjaCard.mock(type: .blindAssassin, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )
        XCTAssertEqual(result.pendingInteraction?.type, .counterAttack)
    }

    func test_executeAssassin_pendingInteraction_fromAndTo() async throws {
        mock.stubbedPlayerHands["target"] = []
        let result = try await sut.executeAssassin(
            card: NinjaCard.mock(type: .blindAssassin, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )
        XCTAssertEqual(result.pendingInteraction?.fromPlayerId, "actor")
        XCTAssertEqual(result.pendingInteraction?.toPlayerId, "target")
    }

    func test_executeAssassin_pendingInteraction_attackerCardType() async throws {
        mock.stubbedPlayerHands["target"] = []
        let result = try await sut.executeAssassin(
            card: NinjaCard.mock(type: .blindAssassin, number: 4),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )
        XCTAssertEqual(result.pendingInteraction?.data?["attackerCardType"],
                       NinjaCardType.blindAssassin.rawValue)
    }

    func test_executeAssassin_pendingInteraction_attackerCardNumber() async throws {
        mock.stubbedPlayerHands["target"] = []
        let card = NinjaCard.mock(type: .blindAssassin, number: 5)

        let result = try await sut.executeAssassin(
            card: card, playerId: "actor", targetId: "target",
            context: makeContext()
        )

        XCTAssertEqual(result.pendingInteraction?.data?["attackerCardNumber"], "5")
    }

    func test_executeAssassin_success_isTrue() async throws {
        mock.stubbedPlayerHands["target"] = []
        let result = try await sut.executeAssassin(
            card: NinjaCard.mock(type: .blindAssassin, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )
        XCTAssertTrue(result.success)
    }

    func test_executeAssassin_noRevealedInfo() async throws {
        mock.stubbedPlayerHands["target"] = []
        let result = try await sut.executeAssassin(
            card: NinjaCard.mock(type: .blindAssassin, number: 1),
            playerId: "actor", targetId: "target",
            context: makeContext()
        )
        XCTAssertNil(result.revealedInfo, "刺客效果不揭示資訊")
    }
}
