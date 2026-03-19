//
//  GameEngineTests.swift
//  NinjaNightTests
//

import XCTest
@testable import NinjaNight

final class GameEngineTests: XCTestCase {

    private var sut: GameEngine!

    override func setUpWithError() throws {
        sut = GameEngine(winConditionChecker: WinConditionChecker())
    }

    override func tearDownWithError() throws {
        sut = nil
    }

    // MARK: - Helpers

    private func makePlayers(count: Int) -> [Player] {
        (1...count).map { i in
            Player(
                id: "p\(i)",
                userId: "u\(i)",
                displayName: "Player \(i)",
                isHost: i == 1,
                isReady: true,
                factionCard: nil,
                hand: [],
                isAlive: true,
                honorPoints: 0,
                status: .waiting
            )
        }
    }

    private func makeState(
        players: [Player],
        phase: GamePhase = .action,
        subPhase: ActionSubPhase = .spy
    ) -> GameState {
        GameState(phase: phase, subPhase: subPhase, round: 1, countdown: 30, players: players)
    }

    private func makePlayerWithFaction(id: String, faction: Faction, number: Int, isAlive: Bool = true) -> Player {
        Player(
            id: id, userId: "u_\(id)", displayName: id,
            isHost: false, isReady: true,
            factionCard: FactionCard(faction: faction, number: number),
            hand: [], isAlive: isAlive, honorPoints: 0,
            status: isAlive ? .waiting : .dead
        )
    }

    // MARK: - #14 初始化測試

    func testInitializeGame_WithSixPlayers_ShouldAssignFactionCards() async {
        let players = makePlayers(count: 6)
        let state = await sut.initializeGame(players: players, readyCountdown: 10)

        XCTAssertEqual(state.players.count, 6)
        for player in state.players {
            XCTAssertNotNil(player.factionCard, "\(player.displayName) 應有流派牌")
        }
    }

    func testInitializeGame_FactionCards_ShouldNotDuplicate() async {
        let state = await sut.initializeGame(players: makePlayers(count: 8), readyCountdown: 10)

        let factionKeys = state.players.compactMap { p -> String? in
            guard let f = p.factionCard else { return nil }
            return "\(f.faction.rawValue)_\(f.number)"
        }
        XCTAssertEqual(Set(factionKeys).count, factionKeys.count, "流派牌不應重複")
    }

    func testInitializeGame_InitialPhase_ShouldBeDealing() async {
        let state = await sut.initializeGame(players: makePlayers(count: 4), readyCountdown: 5)

        XCTAssertEqual(state.phase, .dealing)
        XCTAssertEqual(state.round, 1)
        XCTAssertEqual(state.countdown, 5)
    }

    func testInitializeGame_StateStoredInEngine() async {
        let players = makePlayers(count: 6)
        _ = await sut.initializeGame(players: players, readyCountdown: 10)

        let stored = await sut.getState()

        XCTAssertNotNil(stored)
        XCTAssertEqual(stored?.players.count, 6)
    }

    // MARK: - #15 發牌測試

    func testDealCards_FactionCardCount_MatchesPlayerCount() async {
        let playerCount = 7
        let state = await sut.initializeGame(players: makePlayers(count: playerCount), readyCountdown: 10)

        let withFaction = state.players.filter { $0.factionCard != nil }
        XCTAssertEqual(withFaction.count, playerCount)
    }

    func testDealCards_SameFaction_NumbersAreUnique() async {
        let state = await sut.initializeGame(players: makePlayers(count: 10), readyCountdown: 10)

        let lotusNumbers = state.players.compactMap { $0.factionCard }
            .filter { $0.faction == .lotus }.map { $0.number }
        let craneNumbers = state.players.compactMap { $0.factionCard }
            .filter { $0.faction == .crane }.map { $0.number }

        XCTAssertEqual(Set(lotusNumbers).count, lotusNumbers.count, "蓮花派 number 重複")
        XCTAssertEqual(Set(craneNumbers).count, craneNumbers.count, "仙鶴派 number 重複")
    }

    // MARK: - #16 出牌驗證測試

    func testProcessAction_NoGameState_ShouldFail() async {
        let action = PlayerAction(playerId: "p1", cardType: .spy, targetId: "p2", subPhase: .spy)
        let result = await sut.processAction(action)

        XCTAssertFalse(result.success)
        XCTAssertTrue(result.description.contains("尚未開始"))
    }

    func testProcessAction_NotInActionPhase_ShouldFail() async {
        await sut.updateState(makeState(players: makePlayers(count: 4), phase: .drafting))
        let action = PlayerAction(playerId: "p1", cardType: .spy, targetId: "p2", subPhase: .spy)

        let result = await sut.processAction(action)

        XCTAssertFalse(result.success)
        XCTAssertTrue(result.description.contains("行動階段"))
    }

    func testProcessAction_WrongSubPhase_ShouldFail() async {
        await sut.updateState(makeState(players: makePlayers(count: 4), phase: .action, subPhase: .hermit))
        let action = PlayerAction(playerId: "p1", cardType: .spy, targetId: "p2", subPhase: .spy)

        let result = await sut.processAction(action)

        XCTAssertFalse(result.success)
    }

    func testProcessAction_CorrectPhaseAndSubPhase_ShouldSucceed() async {
        await sut.updateState(makeState(players: makePlayers(count: 4), phase: .action, subPhase: .spy))
        let action = PlayerAction(playerId: "p1", cardType: .spy, targetId: "p2", subPhase: .spy)

        let result = await sut.processAction(action)

        XCTAssertTrue(result.success)
    }

    // MARK: - #17 勝負判定測試

    func testDetermineWinner_LotusEliminated_CraneShouldWin() async {
        let players = [
            makePlayerWithFaction(id: "l1", faction: .lotus, number: 1, isAlive: false),
            makePlayerWithFaction(id: "c1", faction: .crane, number: 1, isAlive: true)
        ]
        let state = GameState(phase: .reveal, round: 1, countdown: 0, players: players)

        let winner = await sut.determineWinner(state: state)

        XCTAssertEqual(winner, .crane)
    }

    func testDetermineWinner_CraneEliminated_LotusShouldWin() async {
        let players = [
            makePlayerWithFaction(id: "l1", faction: .lotus, number: 1, isAlive: true),
            makePlayerWithFaction(id: "c1", faction: .crane, number: 1, isAlive: false)
        ]
        let state = GameState(phase: .reveal, round: 1, countdown: 0, players: players)

        let winner = await sut.determineWinner(state: state)

        XCTAssertEqual(winner, .lotus)
    }

    func testDetermineWinner_MastermindAlive_ShouldWinForFaction() async {
        let mastermind = Player(
            id: "m1", userId: "u1", displayName: "Mastermind",
            isHost: false, isReady: true,
            factionCard: FactionCard(faction: .crane, number: 1),
            hand: [NinjaCard(type: .mastermind, number: 0)],
            isAlive: true, honorPoints: 0, status: .waiting
        )
        let lotus = makePlayerWithFaction(id: "l1", faction: .lotus, number: 1)
        let state = GameState(phase: .reveal, round: 1, countdown: 0, players: [mastermind, lotus])

        let winner = await sut.determineWinner(state: state)

        XCTAssertEqual(winner, .crane)
    }

    func testCheckRoninVictory_RoninAlive_ShouldReturnTrue() async {
        let players = [
            makePlayerWithFaction(id: "r1", faction: .ronin, number: 1, isAlive: true),
            makePlayerWithFaction(id: "l1", faction: .lotus, number: 1, isAlive: true)
        ]
        await sut.updateState(GameState(phase: .reveal, round: 1, countdown: 0, players: players))

        let result = await sut.checkRoninVictory()

        XCTAssertTrue(result)
    }

    func testCheckRoninVictory_RoninDead_ShouldReturnFalse() async {
        let players = [
            makePlayerWithFaction(id: "r1", faction: .ronin, number: 1, isAlive: false),
            makePlayerWithFaction(id: "l1", faction: .lotus, number: 1, isAlive: true)
        ]
        await sut.updateState(GameState(phase: .reveal, round: 1, countdown: 0, players: players))

        let result = await sut.checkRoninVictory()

        XCTAssertFalse(result)
    }

    // MARK: - Phase Control

    func testUpdatePhase_ShouldChangePhase() async {
        await sut.updateState(makeState(players: makePlayers(count: 4), phase: .drafting))
        await sut.updatePhase(.action)

        let state = await sut.getState()
        XCTAssertEqual(state?.phase, .action)
    }

    func testStartActionPhase_ShouldSetPhaseAndSubPhase() async {
        await sut.updateState(makeState(players: makePlayers(count: 4), phase: .drafting))
        await sut.startActionPhase()

        let state = await sut.getState()
        XCTAssertEqual(state?.phase, .action)
        XCTAssertEqual(state?.subPhase, .spy)
    }

    func testAdvanceSubPhase_FromSpy_ShouldMoveToHermit() async {
        await sut.updateState(makeState(players: makePlayers(count: 4), phase: .action, subPhase: .spy))
        await sut.advanceSubPhase()

        let state = await sut.getState()
        XCTAssertEqual(state?.subPhase, .hermit)
    }

    func testAdvanceSubPhase_FullCycle_ShouldCoverAllSubPhases() async {
        await sut.updateState(makeState(players: makePlayers(count: 4), phase: .action, subPhase: .spy))

        var observed: [ActionSubPhase] = []
        for _ in 0..<4 {
            await sut.advanceSubPhase()
            if let sub = await sut.getState()?.subPhase {
                observed.append(sub)
            }
        }

        XCTAssertEqual(observed, [.hermit, .trickster, .blindAssassin, .jonin])
    }
}
