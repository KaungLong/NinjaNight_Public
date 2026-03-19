//
//  WinConditionCheckerTests.swift
//  NinjaNightTests
//
//  Created by NinjaNight on 2026/2/8.
//

import XCTest
@testable import NinjaNight

final class WinConditionCheckerTests: XCTestCase {
    
    // MARK: - Properties
    
    private var sut: WinConditionChecker!
    
    // MARK: - Setup
    
    override func setUpWithError() throws {
        sut = WinConditionChecker()
    }
    
    override func tearDownWithError() throws {
        sut = nil
    }
    
    // MARK: - Helper
    
    private func makePlayer(
        id: String,
        faction: Faction,
        factionNumber: Int,
        isAlive: Bool = true,
        hasMastermind: Bool = false
    ) -> Player {
        var hand: [NinjaCard] = []
        if hasMastermind {
            hand.append(NinjaCard(type: .mastermind, number: 0))
        }
        
        return Player(
            id: id,
            userId: "user_\(id)",
            displayName: "Player \(id)",
            isHost: false,
            isReady: true,
            factionCard: FactionCard(faction: faction, number: factionNumber),
            hand: hand,
            isAlive: isAlive,
            honorPoints: 0,
            status: isAlive ? .waiting : .dead
        )
    }
    
    // MARK: - #5 Determine Winner - Lotus Wins
    
    func testDetermineWinner_LotusHasSmallestNumber_LotusShouldWin() {
        // Given
        let lotusSurvivors = [1, 3]  // 蓮花派最小 1
        let craneSurvivors = [2, 4]  // 仙鶴派最小 2
        
        // When
        let winner = sut.determineWinner(lotusSurvivors: lotusSurvivors, craneSurvivors: craneSurvivors)
        
        // Then
        XCTAssertEqual(winner, .lotus)
    }
    
    func testDetermineWinner_CraneEliminated_LotusShouldWin() {
        // Given
        let lotusSurvivors = [1, 2]
        let craneSurvivors: [Int] = []  // 仙鶴派全滅
        
        // When
        let winner = sut.determineWinner(lotusSurvivors: lotusSurvivors, craneSurvivors: craneSurvivors)
        
        // Then
        XCTAssertEqual(winner, .lotus)
    }
    
    // MARK: - #6 Determine Winner - Crane Wins
    
    func testDetermineWinner_CraneHasSmallestNumber_CraneShouldWin() {
        // Given
        let lotusSurvivors = [2, 4]  // 蓮花派最小 2
        let craneSurvivors = [1, 3]  // 仙鶴派最小 1
        
        // When
        let winner = sut.determineWinner(lotusSurvivors: lotusSurvivors, craneSurvivors: craneSurvivors)
        
        // Then
        XCTAssertEqual(winner, .crane)
    }
    
    func testDetermineWinner_LotusEliminated_CraneShouldWin() {
        // Given
        let lotusSurvivors: [Int] = []  // 蓮花派全滅
        let craneSurvivors = [1, 2]
        
        // When
        let winner = sut.determineWinner(lotusSurvivors: lotusSurvivors, craneSurvivors: craneSurvivors)
        
        // Then
        XCTAssertEqual(winner, .crane)
    }
    
    // MARK: - #7 Determine Winner - Tiebreakers
    
    func testDetermineWinner_SameSmallest_CompareNextNumber() {
        // Given
        let lotusSurvivors = [1, 4]  // 最小 1，次小 4
        let craneSurvivors = [1, 2]  // 最小 1，次小 2 → 仙鶴勝
        
        // When
        let winner = sut.determineWinner(lotusSurvivors: lotusSurvivors, craneSurvivors: craneSurvivors)
        
        // Then
        XCTAssertEqual(winner, .crane)
    }
    
    func testDetermineWinner_BothEliminated_LotusWinsByDefault() {
        // Given
        let lotusSurvivors: [Int] = []
        let craneSurvivors: [Int] = []
        
        // When
        let winner = sut.determineWinner(lotusSurvivors: lotusSurvivors, craneSurvivors: craneSurvivors)
        
        // Then
        XCTAssertEqual(winner, .lotus)  // 平手時蓮花派獲勝
    }
    
    func testDetermineWinner_ExactlyEqual_LotusWinsByDefault() {
        // Given
        let lotusSurvivors = [1, 2, 3]
        let craneSurvivors = [1, 2, 3]  // 完全相同
        
        // When
        let winner = sut.determineWinner(lotusSurvivors: lotusSurvivors, craneSurvivors: craneSurvivors)
        
        // Then
        XCTAssertEqual(winner, .lotus)  // 平手時蓮花派獲勝
    }
    
    // MARK: - #8 Special Win Conditions
    
    func testCheckMastermindVictory_HasAliveMastermind_ShouldReturnFaction() {
        // Given
        let mastermindPlayer = makePlayer(id: "p1", faction: .crane, factionNumber: 1, hasMastermind: true)
        let normalPlayer = makePlayer(id: "p2", faction: .lotus, factionNumber: 2)
        
        // When
        let result = sut.checkMastermindVictory(players: [mastermindPlayer, normalPlayer])
        
        // Then
        XCTAssertEqual(result, .crane)  // 首腦持有者的陣營獲勝
    }
    
    func testCheckMastermindVictory_MastermindDead_ShouldReturnNil() {
        // Given
        let mastermindPlayer = makePlayer(id: "p1", faction: .crane, factionNumber: 1, isAlive: false, hasMastermind: true)
        let normalPlayer = makePlayer(id: "p2", faction: .lotus, factionNumber: 2)
        
        // When
        let result = sut.checkMastermindVictory(players: [mastermindPlayer, normalPlayer])
        
        // Then
        XCTAssertNil(result)  // 首腦已死，無特殊獲勝
    }
    
    func testCheckMastermindVictory_RoninWithMastermind_RoninShouldWin() {
        // Given
        let roninMastermind = makePlayer(id: "ronin", faction: .ronin, factionNumber: 1, hasMastermind: true)
        let lotusPlayer = makePlayer(id: "p2", faction: .lotus, factionNumber: 2)
        
        // When
        let result = sut.checkMastermindVictory(players: [roninMastermind, lotusPlayer])
        
        // Then
        XCTAssertEqual(result, .ronin)  // 浪人獨自獲勝
    }
    
    func testCheckRoninVictory_RoninAlive_ShouldReturnTrue() {
        // Given
        let ronin = makePlayer(id: "ronin", faction: .ronin, factionNumber: 1, isAlive: true)
        let lotus = makePlayer(id: "lotus", faction: .lotus, factionNumber: 2)
        
        // When
        let result = sut.checkRoninVictory(players: [ronin, lotus])
        
        // Then
        XCTAssertTrue(result)
    }
    
    func testCheckRoninVictory_RoninDead_ShouldReturnFalse() {
        // Given
        let ronin = makePlayer(id: "ronin", faction: .ronin, factionNumber: 1, isAlive: false)
        let lotus = makePlayer(id: "lotus", faction: .lotus, factionNumber: 2)
        
        // When
        let result = sut.checkRoninVictory(players: [ronin, lotus])
        
        // Then
        XCTAssertFalse(result)
    }
}
