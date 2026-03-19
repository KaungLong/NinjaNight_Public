//
//  RoundParticipationPolicyTests.swift
//  NinjaNightTests
//
//  Phase 4/5：接管、隔離、觀戰、重入之整合情境與壓測
//

import XCTest
@testable import NinjaNight

final class RoundParticipationPolicyTests: XCTestCase {

    func testMultipleTakeovers_CrossRoundRejoin_RemainsStable() {
        let playerIds = (1...7).map { "p\($0)" }
        var states = Dictionary(
            uniqueKeysWithValues: playerIds.map {
                ($0, RoundParticipationState(mode: .active, isolationRoundsRemaining: 0))
            }
        )

        // 同回合多名玩家被接管
        states["p2"] = RoundParticipationState(mode: .mockControlled, isolationRoundsRemaining: 1)
        states["p4"] = RoundParticipationState(mode: .mockControlled, isolationRoundsRemaining: 1)
        states["p6"] = RoundParticipationState(mode: .mockControlled, isolationRoundsRemaining: 1)

        // 下一回合：轉隔離
        states = RoundParticipationPolicy.buildNextRoundMap(from: states, allPlayerIds: playerIds)
        XCTAssertEqual(states["p2"]?.mode, .isolatedThisRound)
        XCTAssertEqual(states["p4"]?.mode, .isolatedThisRound)
        XCTAssertEqual(states["p6"]?.mode, .isolatedThisRound)

        // 隔離回合中 p4 重連 -> 觀戰
        states["p4"] = RoundParticipationState(mode: .spectating, isolationRoundsRemaining: 1)

        // 再下一回合：轉可重入
        states = RoundParticipationPolicy.buildNextRoundMap(from: states, allPlayerIds: playerIds)
        XCTAssertEqual(states["p2"]?.mode, .rejoinNextRound)
        XCTAssertEqual(states["p4"]?.mode, .rejoinNextRound)
        XCTAssertEqual(states["p6"]?.mode, .rejoinNextRound)

        // 再下一回合：完全恢復 active
        states = RoundParticipationPolicy.buildNextRoundMap(from: states, allPlayerIds: playerIds)
        for id in playerIds {
            XCTAssertEqual(states[id]?.mode, .active)
            XCTAssertEqual(states[id]?.isolationRoundsRemaining, 0)
        }
    }

    func testIsolationRounds_TwoRounds_TransitionsPredictably() {
        let playerIds = ["p1", "p2", "p3", "p4"]
        var states: [String: RoundParticipationState] = [
            "p1": .init(mode: .active, isolationRoundsRemaining: 0),
            "p2": .init(mode: .mockControlled, isolationRoundsRemaining: 2),
            "p3": .init(mode: .active, isolationRoundsRemaining: 0),
            "p4": .init(mode: .active, isolationRoundsRemaining: 0)
        ]

        states = RoundParticipationPolicy.buildNextRoundMap(from: states, allPlayerIds: playerIds)
        XCTAssertEqual(states["p2"]?.mode, .isolatedThisRound)
        XCTAssertEqual(states["p2"]?.isolationRoundsRemaining, 2)

        states = RoundParticipationPolicy.buildNextRoundMap(from: states, allPlayerIds: playerIds)
        XCTAssertEqual(states["p2"]?.mode, .isolatedThisRound)
        XCTAssertEqual(states["p2"]?.isolationRoundsRemaining, 1)

        states = RoundParticipationPolicy.buildNextRoundMap(from: states, allPlayerIds: playerIds)
        XCTAssertEqual(states["p2"]?.mode, .rejoinNextRound)
        XCTAssertEqual(states["p2"]?.isolationRoundsRemaining, 0)

        states = RoundParticipationPolicy.buildNextRoundMap(from: states, allPlayerIds: playerIds)
        XCTAssertEqual(states["p2"]?.mode, .active)
        XCTAssertEqual(states["p2"]?.isolationRoundsRemaining, 0)
    }

    func testMockControlled_ObserverFlag_DependsOnMockIdentity() {
        let mode = RoundParticipationMode.mockControlled
        XCTAssertTrue(RoundParticipationPolicy.isObserverOnly(mode: mode, isMockPlayerId: false))
        XCTAssertFalse(RoundParticipationPolicy.isObserverOnly(mode: mode, isMockPlayerId: true))
    }

    func testStress_11Players_300Rounds_MultiTakeoverAndRejoin_NoInvalidState() {
        let playerIds = (1...11).map { "p\($0)" }
        var states = Dictionary(
            uniqueKeysWithValues: playerIds.map {
                ($0, RoundParticipationState(mode: .active, isolationRoundsRemaining: 0))
            }
        )
        var rng = DeterministicRng(seed: 0xC0FFEE)

        for _ in 0..<300 {
            // 隨機新增 0~3 名接管（只挑 active）
            let activeIds = playerIds.filter { states[$0]?.mode == .active }
            let takeoverCount = Int(rng.next() % 4)
            var pool = activeIds
            for _ in 0..<takeoverCount where !pool.isEmpty {
                let index = Int(rng.next() % UInt64(pool.count))
                let id = pool.remove(at: index)
                let rounds = Int(rng.next() % 3) + 1
                states[id] = RoundParticipationState(mode: .mockControlled, isolationRoundsRemaining: rounds)
            }

            // 隨機把隔離玩家標記為觀戰（模擬隔離回合中重連）
            for id in playerIds {
                guard let state = states[id], state.mode == .isolatedThisRound else { continue }
                if rng.next() % 2 == 0 {
                    states[id] = RoundParticipationState(mode: .spectating, isolationRoundsRemaining: state.isolationRoundsRemaining)
                }
            }

            // 跨回合轉換
            states = RoundParticipationPolicy.buildNextRoundMap(from: states, allPlayerIds: playerIds)

            // Invariant 1: 狀態完整
            XCTAssertEqual(states.count, playerIds.count)
            for id in playerIds {
                guard let state = states[id] else {
                    XCTFail("Missing state for \(id)")
                    continue
                }
                XCTAssertGreaterThanOrEqual(state.isolationRoundsRemaining, 0)

                if state.mode == .active || state.mode == .rejoinNextRound {
                    XCTAssertEqual(state.isolationRoundsRemaining, 0)
                }

                let participant = RoundParticipationPolicy.isRoundParticipant(mode: state.mode)
                let observer = RoundParticipationPolicy.isObserverOnly(mode: state.mode, isMockPlayerId: false)

                switch state.mode {
                case .isolatedThisRound, .spectating:
                    XCTAssertFalse(participant)
                    XCTAssertTrue(observer)
                case .active, .rejoinNextRound:
                    XCTAssertTrue(participant)
                    XCTAssertFalse(observer)
                case .mockControlled:
                    XCTAssertTrue(participant)
                    XCTAssertTrue(observer) // 真實玩家被接管時視為觀戰
                }
            }
        }
    }
}

// MARK: - statusBannerText

extension RoundParticipationPolicyTests {

    func testStatusBannerText_Active_ReturnsNil() {
        XCTAssertNil(RoundParticipationPolicy.statusBannerText(for: .active))
    }

    func testStatusBannerText_MockControlled_ReturnsExpectedString() {
        let text = RoundParticipationPolicy.statusBannerText(for: .mockControlled)
        XCTAssertEqual(text, "你目前由系統暫時接管，本回合為觀戰狀態")
    }

    func testStatusBannerText_IsolatedThisRound_ReturnsExpectedString() {
        let text = RoundParticipationPolicy.statusBannerText(for: .isolatedThisRound)
        XCTAssertEqual(text, "你本回合處於隔離狀態，請先觀戰")
    }

    func testStatusBannerText_Spectating_ReturnsExpectedString() {
        let text = RoundParticipationPolicy.statusBannerText(for: .spectating)
        XCTAssertEqual(text, "你目前為觀戰狀態，回合結束後可恢復參與")
    }

    func testStatusBannerText_RejoinNextRound_ReturnsExpectedString() {
        let text = RoundParticipationPolicy.statusBannerText(for: .rejoinNextRound)
        XCTAssertEqual(text, "你將於下一回合恢復參與，暫時觀戰中")
    }

    func testStatusBannerText_AllNonActiveModes_ReturnNonNil() {
        let nonActiveModes: [RoundParticipationMode] = [.mockControlled, .isolatedThisRound, .spectating, .rejoinNextRound]
        for mode in nonActiveModes {
            XCTAssertNotNil(RoundParticipationPolicy.statusBannerText(for: mode), "mode \(mode) should return non-nil")
        }
    }
}

private struct DeterministicRng {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        // xorshift64*
        var x = state
        x ^= x >> 12
        x ^= x << 25
        x ^= x >> 27
        state = x
        return x &* 2685821657736338717
    }
}
