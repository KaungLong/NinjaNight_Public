//
//  PresenceEventHandlerTests.swift
//  NinjaNightTests
//
//  覆蓋 PresenceEventHandler 三個評估方法的核心分支
//

import XCTest
@testable import NinjaNight

@MainActor
final class PresenceEventHandlerTests: XCTestCase {

    private var sut: PresenceEventHandler!

    override func setUp() async throws {
        try await super.setUp()
        sut = PresenceEventHandler()
    }

    override func tearDown() async throws {
        sut = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func makePlayer(
        id: String,
        name: String = "Player",
        isHost: Bool = false,
        isAlive: Bool = true
    ) -> Player {
        Player(
            id: id, userId: "u_\(id)", displayName: name,
            isHost: isHost, isReady: true,
            factionCard: nil, hand: [],
            isAlive: isAlive, honorPoints: 0,
            status: isAlive ? .waiting : .dead
        )
    }

    private func makePresence(connected: Bool, secondsAgo: TimeInterval = 0) -> PlayerPresence {
        PlayerPresence(isConnected: connected, lastSeen: Date() - secondsAgo)
    }

    private func makeContext(
        isHost: Bool = true,
        localPlayerId: String = "p1",
        players: [Player] = [],
        activeHostId: String? = nil,
        participationStates: [String: RoundParticipationState] = [:],
        temporarilyMocked: Set<String> = [],
        dismissedTakeover: Set<String> = [],
        automated: Set<String> = [],
        alertPlayerId: String? = nil
    ) -> PresenceContext {
        PresenceContext(
            isHost: isHost,
            localPlayerId: localPlayerId,
            players: players,
            activeHostId: activeHostId,
            roundParticipationStates: participationStates,
            temporarilyMockControlledPlayerIds: temporarilyMocked,
            dismissedTakeoverPromptPlayerIds: dismissedTakeover,
            automatedPlayerIds: automated,
            disconnectedTakeoverAlertPlayerId: alertPlayerId
        )
    }

    // MARK: - evaluateConnectivityLogs

    func testConnectivityLogs_NonHost_ReturnsEmpty() {
        let presences = ["p2": makePresence(connected: true)]
        let ctx = makeContext(isHost: false, localPlayerId: "p1", players: [makePlayer(id: "p2")])
        // First call (baseline)
        _ = sut.evaluateConnectivityLogs(presences: presences, context: ctx)
        // Second call with change
        let presences2 = ["p2": makePresence(connected: false)]
        let entries = sut.evaluateConnectivityLogs(presences: presences2, context: ctx)
        XCTAssertTrue(entries.isEmpty, "Non-host should not emit connectivity logs")
    }

    func testConnectivityLogs_FirstCall_ReturnsEmptyBaseline() {
        let presences = ["p2": makePresence(connected: true)]
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [makePlayer(id: "p2")])
        let entries = sut.evaluateConnectivityLogs(presences: presences, context: ctx)
        XCTAssertTrue(entries.isEmpty, "First call should only establish baseline")
    }

    func testConnectivityLogs_OnDisconnect_EmitsLogEntry() {
        let p2 = makePlayer(id: "p2", name: "Alice")
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [p2])

        // Baseline
        _ = sut.evaluateConnectivityLogs(presences: ["p2": makePresence(connected: true)], context: ctx)
        // Disconnect
        let entries = sut.evaluateConnectivityLogs(presences: ["p2": makePresence(connected: false)], context: ctx)

        XCTAssertEqual(entries.count, 1)
        XCTAssertTrue(entries[0].publicMessage.contains("Alice"))
    }

    func testConnectivityLogs_OnReconnect_EmitsLogEntry() {
        let p2 = makePlayer(id: "p2", name: "Bob")
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [p2])

        _ = sut.evaluateConnectivityLogs(presences: ["p2": makePresence(connected: false)], context: ctx)
        let entries = sut.evaluateConnectivityLogs(presences: ["p2": makePresence(connected: true)], context: ctx)

        XCTAssertEqual(entries.count, 1)
    }

    func testConnectivityLogs_NoChange_EmitsNoEntry() {
        let p2 = makePlayer(id: "p2")
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [p2])

        _ = sut.evaluateConnectivityLogs(presences: ["p2": makePresence(connected: true)], context: ctx)
        let entries = sut.evaluateConnectivityLogs(presences: ["p2": makePresence(connected: true)], context: ctx)

        XCTAssertTrue(entries.isEmpty)
    }

    func testConnectivityLogs_SkipsLocalPlayer() {
        let p1 = makePlayer(id: "p1")
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [p1])

        _ = sut.evaluateConnectivityLogs(presences: ["p1": makePresence(connected: true)], context: ctx)
        let entries = sut.evaluateConnectivityLogs(presences: ["p1": makePresence(connected: false)], context: ctx)

        XCTAssertTrue(entries.isEmpty, "Local player changes should not generate log entries")
    }

    func testConnectivityLogs_SkipsMockPlayers() {
        let mockPlayer = makePlayer(id: "mock_p2")
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [mockPlayer])

        _ = sut.evaluateConnectivityLogs(presences: ["mock_p2": makePresence(connected: true)], context: ctx)
        let entries = sut.evaluateConnectivityLogs(presences: ["mock_p2": makePresence(connected: false)], context: ctx)

        XCTAssertTrue(entries.isEmpty, "Mock player changes should not generate log entries")
    }

    // MARK: - evaluateHostFailover

    func testHostFailover_LocalIsAlreadyHost_ReturnsNil() {
        let p1 = makePlayer(id: "p1", isHost: true)
        let presences = ["p1": makePresence(connected: true)]
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [p1], activeHostId: "p1")
        XCTAssertNil(sut.evaluateHostFailover(presences: presences, context: ctx))
    }

    func testHostFailover_HostIsOnlineAndHealthy_ReturnsNil() {
        let host = makePlayer(id: "host", isHost: true)
        let p1 = makePlayer(id: "p1")
        let presences: [String: PlayerPresence] = [
            "host": makePresence(connected: true),
            "p1": makePresence(connected: true)
        ]
        let ctx = makeContext(isHost: false, localPlayerId: "p1", players: [host, p1], activeHostId: "host")
        XCTAssertNil(sut.evaluateHostFailover(presences: presences, context: ctx))
    }

    func testHostFailover_HostOfflineButBelowThreshold_ReturnsNil() {
        // AppConfigStore default threshold = 22s, use 5s (below threshold)
        let host = makePlayer(id: "host", isHost: true)
        let p1 = makePlayer(id: "p1")
        let presences: [String: PlayerPresence] = [
            "host": makePresence(connected: false, secondsAgo: 5),
            "p1": makePresence(connected: true)
        ]
        let ctx = makeContext(isHost: false, localPlayerId: "p1", players: [host, p1], activeHostId: "host")
        XCTAssertNil(sut.evaluateHostFailover(presences: presences, context: ctx))
    }

    func testHostFailover_LocalIsMockPlayer_ReturnsNil() {
        let host = makePlayer(id: "host", isHost: true)
        let presences: [String: PlayerPresence] = [
            "host": makePresence(connected: false, secondsAgo: 60)
        ]
        let ctx = makeContext(isHost: false, localPlayerId: "mock_p1", players: [host], activeHostId: "host")
        XCTAssertNil(sut.evaluateHostFailover(presences: presences, context: ctx))
    }

    func testHostFailover_HostOfflinePastThresholdAndLocalIsFirst_ReturnsEvaluation() {
        // p1 is alphabetically first among connected players → elected host
        let host = makePlayer(id: "zhost", isHost: true)
        let p1 = makePlayer(id: "p1")
        let presences: [String: PlayerPresence] = [
            "zhost": makePresence(connected: false, secondsAgo: 60),
            "p1": makePresence(connected: true)
        ]
        let ctx = makeContext(isHost: false, localPlayerId: "p1", players: [host, p1], activeHostId: "zhost")
        let result = sut.evaluateHostFailover(presences: presences, context: ctx)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.oldHostId, "zhost")
        XCTAssertEqual(result?.newHostId, "p1")
    }

    func testHostFailover_CooldownActive_ReturnsNilAfterRecentAttempt() {
        let host = makePlayer(id: "zhost", isHost: true)
        let p1 = makePlayer(id: "p1")
        let presences: [String: PlayerPresence] = [
            "zhost": makePresence(connected: false, secondsAgo: 60),
            "p1": makePresence(connected: true)
        ]
        let ctx = makeContext(isHost: false, localPlayerId: "p1", players: [host, p1], activeHostId: "zhost")

        // First attempt succeeds
        let first = sut.evaluateHostFailover(presences: presences, context: ctx)
        XCTAssertNotNil(first)
        sut.markFailoverAttempt()

        // Immediate second attempt should be blocked by cooldown
        let second = sut.evaluateHostFailover(presences: presences, context: ctx)
        XCTAssertNil(second, "Should be throttled by cooldown")
    }

    // MARK: - evaluateTakeoverCandidates

    func testTakeover_NonHost_ReturnsEmptyEvaluation() {
        let ctx = makeContext(isHost: false)
        let result = sut.evaluateTakeoverCandidates(presences: [:], context: ctx)
        XCTAssertNil(result.showAlert)
        XCTAssertFalse(result.clearCurrentAlert)
        XCTAssertTrue(result.reconnectedPlayers.isEmpty)
    }

    func testTakeover_PlayerOfflinePastThreshold_ShowsAlert() {
        // AppConfigStore default takeoverThreshold = 15s, use 60s
        let p2 = makePlayer(id: "p2", name: "Alice")
        let presences = ["p2": makePresence(connected: false, secondsAgo: 60)]
        let ctx = makeContext(
            isHost: true, localPlayerId: "p1",
            players: [p2],
            participationStates: ["p2": RoundParticipationState(mode: .active)]
        )
        let result = sut.evaluateTakeoverCandidates(presences: presences, context: ctx)
        XCTAssertEqual(result.showAlert?.playerId, "p2")
        XCTAssertEqual(result.showAlert?.displayName, "Alice")
    }

    func testTakeover_PlayerOfflineBelowThreshold_NoAlert() {
        let p2 = makePlayer(id: "p2")
        let presences = ["p2": makePresence(connected: false, secondsAgo: 3)]
        let ctx = makeContext(
            isHost: true, localPlayerId: "p1",
            players: [p2],
            participationStates: ["p2": RoundParticipationState(mode: .active)]
        )
        let result = sut.evaluateTakeoverCandidates(presences: presences, context: ctx)
        XCTAssertNil(result.showAlert)
    }

    func testTakeover_PlayerReconnects_RemovesFromDismissedSet() {
        let p2 = makePlayer(id: "p2")
        let presences = ["p2": makePresence(connected: true)]
        let ctx = makeContext(
            isHost: true, localPlayerId: "p1",
            players: [p2],
            dismissedTakeover: ["p2"]
        )
        let result = sut.evaluateTakeoverCandidates(presences: presences, context: ctx)
        XCTAssertTrue(result.reconnectedPlayers.contains("p2"))
    }

    func testTakeover_IsolatedPlayerReconnects_MarkedForSpectating() {
        let p2 = makePlayer(id: "p2")
        let presences = ["p2": makePresence(connected: true)]
        let ctx = makeContext(
            isHost: true, localPlayerId: "p1",
            players: [p2],
            participationStates: ["p2": RoundParticipationState(mode: .isolatedThisRound)]
        )
        let result = sut.evaluateTakeoverCandidates(presences: presences, context: ctx)
        XCTAssertTrue(result.isolatedPlayersToSpectating.contains("p2"))
    }

    func testTakeover_CurrentAlertPlayerReconnects_ClearsAlert() {
        let p2 = makePlayer(id: "p2")
        let presences = ["p2": makePresence(connected: true)]
        let ctx = makeContext(
            isHost: true, localPlayerId: "p1",
            players: [p2],
            alertPlayerId: "p2"
        )
        let result = sut.evaluateTakeoverCandidates(presences: presences, context: ctx)
        XCTAssertTrue(result.clearCurrentAlert)
    }

    func testTakeover_SkipsMockPlayers() {
        let mockPlayer = makePlayer(id: "mock_p2")
        let presences = ["mock_p2": makePresence(connected: false, secondsAgo: 60)]
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [mockPlayer])
        let result = sut.evaluateTakeoverCandidates(presences: presences, context: ctx)
        XCTAssertNil(result.showAlert)
    }

    func testTakeover_SkipsAlreadyMockControlledPlayers() {
        let p2 = makePlayer(id: "p2")
        let presences = ["p2": makePresence(connected: false, secondsAgo: 60)]
        let ctx = makeContext(
            isHost: true, localPlayerId: "p1",
            players: [p2],
            participationStates: ["p2": RoundParticipationState(mode: .active)],
            temporarilyMocked: ["p2"]
        )
        let result = sut.evaluateTakeoverCandidates(presences: presences, context: ctx)
        XCTAssertNil(result.showAlert)
    }

    // MARK: - reset

    func testReset_ClearsConnectivitySnapshot() {
        let p2 = makePlayer(id: "p2")
        let ctx = makeContext(isHost: true, localPlayerId: "p1", players: [p2])
        _ = sut.evaluateConnectivityLogs(presences: ["p2": makePresence(connected: true)], context: ctx)
        sut.reset()
        // After reset, next call is again baseline (no entries)
        let entries = sut.evaluateConnectivityLogs(presences: ["p2": makePresence(connected: false)], context: ctx)
        XCTAssertTrue(entries.isEmpty, "After reset, first call is again baseline")
    }

    func testReset_ClearsFailoverTimestamp() {
        sut.markFailoverAttempt()
        XCTAssertNotNil(sut.lastHostFailoverAttemptAt)
        sut.reset()
        XCTAssertNil(sut.lastHostFailoverAttemptAt)
    }
}
