//
//  GameProgressTests.swift
//  NinjaNightTests
//

import XCTest
@testable import NinjaNight

final class GameProgressTests: XCTestCase {

    // MARK: - isAllCompleted

    func testIsAllCompleted_EmptyRequired_ReturnsTrue() {
        let sut = GameProgress(required: [], completed: [])
        XCTAssertTrue(sut.isAllCompleted)
    }

    func testIsAllCompleted_AllPlayersCompleted_ReturnsTrue() {
        let sut = GameProgress(required: ["p1", "p2"], completed: ["p1", "p2"])
        XCTAssertTrue(sut.isAllCompleted)
    }

    func testIsAllCompleted_PartialCompletion_ReturnsFalse() {
        let sut = GameProgress(required: ["p1", "p2"], completed: ["p1"])
        XCTAssertFalse(sut.isAllCompleted)
    }

    func testIsAllCompleted_NoneCompleted_ReturnsFalse() {
        let sut = GameProgress(required: ["p1", "p2"], completed: [])
        XCTAssertFalse(sut.isAllCompleted)
    }

    func testIsAllCompleted_CompletedSuperset_ReturnsTrue() {
        // completed 可以包含 required 以外的玩家（寬鬆判斷）
        let sut = GameProgress(required: ["p1"], completed: ["p1", "p2"])
        XCTAssertTrue(sut.isAllCompleted)
    }

    // MARK: - isRequiredEmpty

    func testIsRequiredEmpty_EmptyRequired_ReturnsTrue() {
        XCTAssertTrue(GameProgress(required: [], completed: []).isRequiredEmpty)
    }

    func testIsRequiredEmpty_NonEmptyRequired_ReturnsFalse() {
        XCTAssertFalse(GameProgress(required: ["p1"], completed: []).isRequiredEmpty)
    }

    // MARK: - waiting

    func testWaiting_ReturnsPlayersNotYetCompleted() {
        let sut = GameProgress(required: ["p1", "p2", "p3"], completed: ["p1"])
        XCTAssertEqual(Set(sut.waiting), Set(["p2", "p3"]))
    }

    func testWaiting_AllCompleted_ReturnsEmpty() {
        let sut = GameProgress(required: ["p1"], completed: ["p1"])
        XCTAssertTrue(sut.waiting.isEmpty)
    }

    // MARK: - completionPercentage

    func testCompletionPercentage_EmptyRequired_ReturnsZero() {
        XCTAssertEqual(GameProgress(required: [], completed: []).completionPercentage, 0.0)
    }

    func testCompletionPercentage_HalfCompleted_Returns0_5() {
        let sut = GameProgress(required: ["p1", "p2"], completed: ["p1"])
        XCTAssertEqual(sut.completionPercentage, 0.5, accuracy: 0.001)
    }

    func testCompletionPercentage_AllCompleted_Returns1_0() {
        let sut = GameProgress(required: ["p1", "p2"], completed: ["p1", "p2"])
        XCTAssertEqual(sut.completionPercentage, 1.0, accuracy: 0.001)
    }

    // MARK: - markCompleted

    func testMarkCompleted_AddsPlayer() {
        var sut = GameProgress(required: ["p1", "p2"], completed: [])
        sut.markCompleted("p1")
        XCTAssertTrue(sut.completed.contains("p1"))
    }

    func testMarkCompleted_Idempotent_NoDuplicate() {
        var sut = GameProgress(required: ["p1"], completed: ["p1"])
        sut.markCompleted("p1")
        XCTAssertEqual(sut.completed.filter { $0 == "p1" }.count, 1)
    }

    // MARK: - reset

    func testReset_ClearsCompletedAndSetsNewRequired() {
        var sut = GameProgress(required: ["p1"], completed: ["p1"])
        sut.reset(required: ["p2", "p3"])
        XCTAssertEqual(Set(sut.required), Set(["p2", "p3"]))
        XCTAssertTrue(sut.completed.isEmpty)
    }

    // MARK: - Factory Methods

    func testRequiringSingle_SetsCorrectRequired() {
        let sut = GameProgress.requiring("p1")
        XCTAssertEqual(sut.required, ["p1"])
        XCTAssertTrue(sut.completed.isEmpty)
    }

    func testRequiringArray_SetsCorrectRequired() {
        let sut = GameProgress.requiring(["p1", "p2"])
        XCTAssertEqual(Set(sut.required), Set(["p1", "p2"]))
        XCTAssertTrue(sut.completed.isEmpty)
    }

    func testRequiringAll_UsesPlayerIds() {
        let players = [
            Player.mock(id: "p1"),
            Player.mock(id: "p2"),
            Player.mock(id: "p3")
        ]
        let sut = GameProgress.requiringAll(players)
        XCTAssertEqual(Set(sut.required), Set(["p1", "p2", "p3"]))
    }

    func testAlreadyCompleted_RequiredAndCompletedBothSet() {
        let sut = GameProgress.alreadyCompleted("p1")
        XCTAssertEqual(sut.required, ["p1"])
        XCTAssertEqual(sut.completed, ["p1"])
        XCTAssertTrue(sut.isAllCompleted)
    }

    // MARK: - Codable round-trip

    func testCodable_RoundTrip_PreservesValues() throws {
        let original = GameProgress(required: ["p1", "p2"], completed: ["p1"])
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(GameProgress.self, from: data)
        XCTAssertEqual(Set(decoded.required), Set(original.required))
        XCTAssertEqual(Set(decoded.completed), Set(original.completed))
    }

    func testCodable_MissingFields_DefaultsToEmpty() throws {
        // Firebase 可能省略空陣列欄位
        let json = "{}".data(using: .utf8)!
        let decoded = try JSONDecoder().decode(GameProgress.self, from: json)
        XCTAssertTrue(decoded.required.isEmpty)
        XCTAssertTrue(decoded.completed.isEmpty)
        XCTAssertTrue(decoded.isAllCompleted)
    }
}
