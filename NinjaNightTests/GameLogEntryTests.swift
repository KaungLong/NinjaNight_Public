//
//  GameLogEntryTests.swift
//  NinjaNightTests
//

import XCTest
@testable import NinjaNight

final class GameLogEntryTests: XCTestCase {

    // MARK: - displayMessage

    func testDisplayMessage_PublicViewer_ReturnsPublicMessage() {
        let sut = GameLogEntry(
            type: .factionViewed,
            actorId: "p1", actorName: "Alice",
            publicMessage: "Public",
            privateMessage: "Private",
            visibleToPlayerIds: ["p1"]
        )
        XCTAssertEqual(sut.displayMessage(viewerId: "p2", isGameEnded: false), "Public")
    }

    func testDisplayMessage_AuthorizedViewer_ReturnsPrivateMessage() {
        let sut = GameLogEntry(
            type: .factionViewed,
            actorId: "p1", actorName: "Alice",
            publicMessage: "Public",
            privateMessage: "Private",
            visibleToPlayerIds: ["p1"]
        )
        XCTAssertEqual(sut.displayMessage(viewerId: "p1", isGameEnded: false), "Private")
    }

    func testDisplayMessage_GameEnded_EveryoneSeesPrivate() {
        let sut = GameLogEntry(
            type: .factionViewed,
            actorId: "p1", actorName: "Alice",
            publicMessage: "Public",
            privateMessage: "Private",
            visibleToPlayerIds: ["p1"]
        )
        XCTAssertEqual(sut.displayMessage(viewerId: "p2", isGameEnded: true), "Private")
    }

    func testDisplayMessage_NoPrivateMessage_AlwaysReturnsPublic() {
        let sut = GameLogEntry(
            type: .cardPlayed,
            actorId: "p1", actorName: "Alice",
            publicMessage: "played a card"
        )
        XCTAssertEqual(sut.displayMessage(viewerId: "p1", isGameEnded: true), "played a card")
    }

    // MARK: - message computed property

    func testMessage_ReturnsPublicMessage() {
        let sut = GameLogEntry(
            type: .phaseStarted,
            actorId: "system", actorName: "系統",
            publicMessage: "進入密探階段",
            privateMessage: "secret"
        )
        XCTAssertEqual(sut.message, "進入密探階段")
    }

    // MARK: - Phase factory methods

    func testPhaseStarted_SetsCorrectFields() {
        let sut = GameLogEntry.phaseStarted(phase: "密探階段")
        XCTAssertEqual(sut.type, .phaseStarted)
        XCTAssertEqual(sut.actorId, "system")
        XCTAssertFalse(sut.isHighlight)
        XCTAssertTrue(sut.publicMessage.contains("密探階段"))
    }

    func testPhaseEnded_SetsCorrectFields() {
        let sut = GameLogEntry.phaseEnded(phase: "密探")
        XCTAssertEqual(sut.type, .phaseEnded)
        XCTAssertFalse(sut.isHighlight)
    }

    func testGameFinished_IsHighlight() {
        let sut = GameLogEntry.gameFinished(summary: "蓮花派勝利", round: 3)
        XCTAssertEqual(sut.type, .gameFinished)
        XCTAssertTrue(sut.isHighlight)
        XCTAssertEqual(sut.round, 3)
    }

    func testFactionReceived_OnlySelfCanSee() {
        let sut = GameLogEntry.factionReceived(
            playerId: "p1", playerName: "Alice",
            faction: PlayerFaction(type: "lotus", number: 1)
        )
        XCTAssertEqual(sut.type, .factionReceived)
        XCTAssertEqual(sut.publicMessage, "")
        XCTAssertFalse(sut.isHighlight)
        XCTAssertTrue(sut.visibleToPlayerIds.contains("p1"))
        XCTAssertNotNil(sut.privateMessage)
    }

    func testPlayerConnectionChanged_Connected_ContainsReconnected() {
        let sut = GameLogEntry.playerConnectionChanged(playerId: "p1", playerName: "Alice", isConnected: true)
        XCTAssertTrue(sut.publicMessage.contains("重新連線"))
        XCTAssertTrue(sut.isHighlight)
    }

    func testPlayerConnectionChanged_Disconnected_ContainsInterrupted() {
        let sut = GameLogEntry.playerConnectionChanged(playerId: "p1", playerName: "Alice", isConnected: false)
        XCTAssertTrue(sut.publicMessage.contains("連線中斷"))
    }

    // MARK: - Draft factory methods

    func testDraftKept_PrivateOnly() {
        let sut = GameLogEntry.draftKept(playerId: "p1", playerName: "Alice", cardName: "密探", round: 2)
        XCTAssertEqual(sut.publicMessage, "")
        XCTAssertTrue(sut.visibleToPlayerIds.contains("p1"))
        XCTAssertNotNil(sut.privateMessage)
    }

    func testDraftReceived_PrivateOnly() {
        let sut = GameLogEntry.draftReceived(playerId: "p1", playerName: "Alice", sourceName: "Bob", cardCount: 2)
        XCTAssertEqual(sut.publicMessage, "")
        XCTAssertTrue(sut.visibleToPlayerIds.contains("p1"))
    }

    func testDraftPassed_PublicMessage() {
        let sut = GameLogEntry.draftPassed(playerId: "p1", playerName: "Alice", targetName: "Bob", cardCount: 2, round: 1)
        XCTAssertFalse(sut.publicMessage.isEmpty)
        XCTAssertTrue(sut.visibleToPlayerIds.isEmpty)
    }

    // MARK: - Card factory methods

    func testCardPlayed_SetsCardFields() {
        let card = NinjaCard.mock(type: .spy, number: 3)
        let sut = GameLogEntry.cardPlayed(actorId: "p1", actorName: "Alice", card: card)
        XCTAssertEqual(sut.type, .cardPlayed)
        XCTAssertEqual(sut.cardType, .spy)
        XCTAssertEqual(sut.cardNumber, 3)
        XCTAssertFalse(sut.isHighlight)
    }

    func testFactionViewed_ActorCanSeeResult() {
        let card = NinjaCard.mock(type: .spy, number: 2)
        let faction = PlayerFaction(type: "crane", number: 2)
        let sut = GameLogEntry.factionViewed(
            actorId: "p1", actorName: "Alice",
            targetId: "p2", targetName: "Bob",
            card: card, revealedFaction: faction
        )
        XCTAssertTrue(sut.visibleToPlayerIds.contains("p1"))
        XCTAssertNotNil(sut.privateMessage)
        XCTAssertTrue(sut.isHighlight)
    }

    func testFactionViewed_NoRevealedFaction_NoPrivateMessage() {
        let card = NinjaCard.mock(type: .spy, number: 2)
        let sut = GameLogEntry.factionViewed(
            actorId: "p1", actorName: "Alice",
            targetId: "p2", targetName: "Bob",
            card: card
        )
        XCTAssertNil(sut.privateMessage)
    }

    func testAttackLaunched_IsHighlight() {
        let card = NinjaCard.mock(type: .blindAssassin, number: 1)
        let sut = GameLogEntry.attackLaunched(
            actorId: "p1", actorName: "Alice",
            targetId: "p2", targetName: "Bob", card: card
        )
        XCTAssertEqual(sut.type, .attackLaunched)
        XCTAssertTrue(sut.isHighlight)
    }

    func testPlayerKilled_SetsTargetFields() {
        let sut = GameLogEntry.playerKilled(
            actorId: "p1", actorName: "Alice",
            targetId: "p2", targetName: "Bob"
        )
        XCTAssertEqual(sut.type, .playerKilled)
        XCTAssertEqual(sut.targetIds, ["p2"])
        XCTAssertTrue(sut.isHighlight)
    }

    // MARK: - Combat factory methods

    func testRoundStarted_ContainsRoundNumber() {
        let sut = GameLogEntry.roundStarted(round: 3)
        XCTAssertTrue(sut.publicMessage.contains("3"))
        XCTAssertTrue(sut.isHighlight)
    }

    func testAttackResult_IsHighlight() {
        let sut = GameLogEntry.attackResult(
            actorId: "p1", actorName: "Alice",
            targetId: "p2", targetName: "Bob",
            description: "攻擊成功"
        )
        XCTAssertEqual(sut.type, .attackLaunched)
        XCTAssertTrue(sut.isHighlight)
    }

    // MARK: - Codable round-trip

    func testCodable_RoundTrip_PreservesVisibility() throws {
        let original = GameLogEntry(
            type: .factionViewed,
            actorId: "p1", actorName: "Alice",
            publicMessage: "查看",
            privateMessage: "蓮花派",
            visibleToPlayerIds: ["p1", "p2"]
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(GameLogEntry.self, from: data)
        XCTAssertEqual(decoded.visibleToPlayerIds, original.visibleToPlayerIds)
        XCTAssertEqual(decoded.privateMessage, original.privateMessage)
        XCTAssertEqual(decoded.type, original.type)
    }

    func testCodable_MissingVisibleToPlayerIds_DefaultsToEmpty() throws {
        // 舊格式不含 visibleToPlayerIds
        let json = """
        {
          "id": "00000000-0000-0000-0000-000000000001",
          "timestamp": 0,
          "type": "cardPlayed",
          "actorId": "p1",
          "actorName": "Alice",
          "publicMessage": "played",
          "isHighlight": false,
          "round": 1
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(GameLogEntry.self, from: json)
        XCTAssertTrue(decoded.visibleToPlayerIds.isEmpty)
    }
}
