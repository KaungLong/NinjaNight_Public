//
//  ExecutionQueuePolicyTests.swift
//  NinjaNightTests
//

import XCTest
@testable import NinjaNight

final class ExecutionQueuePolicyTests: XCTestCase {

    // MARK: - sortedByCardNumber

    func testSortedByCardNumber_AlreadySorted_Unchanged() {
        let entries: [(playerId: String, card: NinjaCard)] = [
            ("p1", NinjaCard.mock(type: .spy, number: 1)),
            ("p2", NinjaCard.mock(type: .spy, number: 3)),
            ("p3", NinjaCard.mock(type: .spy, number: 5))
        ]
        let result = ExecutionQueuePolicy.sortedByCardNumber(entries)
        XCTAssertEqual(result.map(\.card.number), [1, 3, 5])
    }

    func testSortedByCardNumber_Unsorted_SortsAscending() {
        let entries: [(playerId: String, card: NinjaCard)] = [
            ("p1", NinjaCard.mock(type: .spy, number: 6)),
            ("p2", NinjaCard.mock(type: .spy, number: 2)),
            ("p3", NinjaCard.mock(type: .spy, number: 4))
        ]
        let result = ExecutionQueuePolicy.sortedByCardNumber(entries)
        XCTAssertEqual(result.map(\.card.number), [2, 4, 6])
        XCTAssertEqual(result.map(\.playerId), ["p2", "p3", "p1"])
    }

    func testSortedByCardNumber_SingleEntry_ReturnsSame() {
        let entries: [(playerId: String, card: NinjaCard)] = [
            ("p1", NinjaCard.mock(type: .spy, number: 3))
        ]
        let result = ExecutionQueuePolicy.sortedByCardNumber(entries)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].playerId, "p1")
    }

    func testSortedByCardNumber_EmptyList_ReturnsEmpty() {
        let result = ExecutionQueuePolicy.sortedByCardNumber([])
        XCTAssertTrue(result.isEmpty)
    }

    func testSortedByCardNumber_DifferentCardTypes_SortsByNumber() {
        let entries: [(playerId: String, card: NinjaCard)] = [
            ("p1", NinjaCard.mock(type: .jonin, number: 5)),
            ("p2", NinjaCard.mock(type: .blindAssassin, number: 2)),
            ("p3", NinjaCard.mock(type: .hermit, number: 4))
        ]
        let result = ExecutionQueuePolicy.sortedByCardNumber(entries)
        XCTAssertEqual(result.map(\.card.number), [2, 4, 5])
    }

    // MARK: - shouldSkipExecution

    func testShouldSkipExecution_NilPlayer_ReturnsFalse() {
        XCTAssertFalse(ExecutionQueuePolicy.shouldSkipExecution(player: nil))
    }

    func testShouldSkipExecution_AlivePlayer_ReturnsFalse() {
        let player = Player.mock(id: "p1", isAlive: true)
        XCTAssertFalse(ExecutionQueuePolicy.shouldSkipExecution(player: player))
    }

    func testShouldSkipExecution_DeadPlayer_ReturnsTrue() {
        let player = Player.mock(id: "p1", isAlive: false)
        XCTAssertTrue(ExecutionQueuePolicy.shouldSkipExecution(player: player))
    }
}
