//
//  GameSetupHelperTests.swift
//  NinjaNightTests
//

import XCTest
@testable import NinjaNight

final class GameSetupHelperTests: XCTestCase {

    // MARK: - generateDeck

    func testGenerateDeck_Returns33Cards() {
        let deck = GameSetupHelper.generateDeck()
        XCTAssertEqual(deck.count, 33)
    }

    func testGenerateDeck_ContainsExpectedCardTypes() {
        let deck = GameSetupHelper.generateDeck()
        let types = Set(deck.map(\.type))
        // 至少包含主要牌型
        XCTAssertTrue(types.contains(.spy))
        XCTAssertTrue(types.contains(.hermit))
        XCTAssertTrue(types.contains(.blindAssassin))
        XCTAssertTrue(types.contains(.jonin))
    }

    func testGenerateDeck_NumbersAreValid() {
        let deck = GameSetupHelper.generateDeck()
        // 所有主動牌編號應在 1–6 範圍內
        for card in deck where card.type.isActiveCard {
            XCTAssertTrue((1...6).contains(card.number), "\(card.type) #\(card.number) 編號超出範圍")
        }
    }

    // MARK: - generateFactions

    func testGenerateFactions_EvenCount_NoRonin() {
        let factions = GameSetupHelper.generateFactions(for: 6)
        let hasRonin = factions.contains { $0.0 == "ronin" }
        XCTAssertFalse(hasRonin)
        XCTAssertEqual(factions.count, 6)
    }

    func testGenerateFactions_OddCount_OneRonin() {
        let factions = GameSetupHelper.generateFactions(for: 5)
        let ronins = factions.filter { $0.0 == "ronin" }
        XCTAssertEqual(ronins.count, 1)
        XCTAssertEqual(factions.count, 5)
    }

    func testGenerateFactions_EvenCount_EqualLotusAndCrane() {
        let factions = GameSetupHelper.generateFactions(for: 4)
        let lotus = factions.filter { $0.0 == "lotus" }.count
        let crane = factions.filter { $0.0 == "crane" }.count
        XCTAssertEqual(lotus, crane)
    }

    func testGenerateFactions_OddCount_EqualLotusAndCrane() {
        let factions = GameSetupHelper.generateFactions(for: 7)
        let lotus = factions.filter { $0.0 == "lotus" }.count
        let crane = factions.filter { $0.0 == "crane" }.count
        XCTAssertEqual(lotus, crane)
    }

    func testGenerateFactions_LotusNumbersAreUnique() {
        let factions = GameSetupHelper.generateFactions(for: 6)
        let lotusNumbers = factions.filter { $0.0 == "lotus" }.map(\.1)
        XCTAssertEqual(lotusNumbers.count, Set(lotusNumbers).count)
    }

    func testGenerateFactions_TwoPlayers_OneEach() {
        let factions = GameSetupHelper.generateFactions(for: 2)
        XCTAssertEqual(factions.count, 2)
        XCTAssertEqual(factions.filter { $0.0 == "lotus" }.count, 1)
        XCTAssertEqual(factions.filter { $0.0 == "crane" }.count, 1)
    }

    // MARK: - generateHandsWithHostPreAssignment

    func testGenerateHands_EachPlayerGetsCorrectCardCount() {
        let playerIds = ["host", "p2", "p3", "p4"]
        let hands = GameSetupHelper.generateHandsWithHostPreAssignment(
            hostId: "host", allPlayerIds: playerIds, cardsPerPlayer: 3
        )
        for playerId in playerIds {
            XCTAssertEqual(hands[playerId]?.count, 3, "\(playerId) should have 3 cards")
        }
    }

    func testGenerateHands_AllPlayersReceiveHands() {
        let playerIds = ["p1", "p2", "p3"]
        let hands = GameSetupHelper.generateHandsWithHostPreAssignment(
            hostId: "p1", allPlayerIds: playerIds
        )
        XCTAssertEqual(hands.count, 3)
    }

    func testGenerateHands_NoCardDuplicates() {
        let playerIds = ["p1", "p2", "p3", "p4"]
        let hands = GameSetupHelper.generateHandsWithHostPreAssignment(
            hostId: "p1", allPlayerIds: playerIds, cardsPerPlayer: 3
        )
        let allDealt = hands.values.flatMap { $0 }
        let uniqueCardIds = Set(allDealt.map(\.id))
        XCTAssertEqual(allDealt.count, uniqueCardIds.count, "Duplicate cards detected")
    }

    func testGenerateHands_HostIdNotInList_FallsBackToFirst() {
        let playerIds = ["p1", "p2"]
        // hostId "unknown" 不在列表中，應 fallback 到 "p1"
        let hands = GameSetupHelper.generateHandsWithHostPreAssignment(
            hostId: "unknown", allPlayerIds: playerIds, cardsPerPlayer: 3
        )
        XCTAssertNotNil(hands["p1"])
        XCTAssertNotNil(hands["p2"])
    }

    func testGenerateHands_TwoCardsPerPlayer_EachGetsTwo() {
        let playerIds = ["p1", "p2", "p3"]
        let hands = GameSetupHelper.generateHandsWithHostPreAssignment(
            hostId: "p1", allPlayerIds: playerIds, cardsPerPlayer: 2
        )
        for playerId in playerIds {
            XCTAssertEqual(hands[playerId]?.count, 2)
        }
    }
}
