//
//  DraftEngineTests.swift
//  NinjaNightTests
//
//  Created by NinjaNight on 2026/2/8.
//

import XCTest
@testable import NinjaNight

final class DraftEngineTests: XCTestCase {
    
    // MARK: - Properties
    
    private var sut: DraftEngine!
    
    // MARK: - Setup
    
    override func setUpWithError() throws {
        sut = DraftEngine()
    }
    
    override func tearDownWithError() throws {
        sut = nil
    }
    
    // MARK: - #9 Draft Setup Tests
    
    func testPrepareDraftHands_WithFourPlayers_ShouldReturnFourHands() {
        // Given
        let playerCount = 4
        
        // When
        let hands = sut.prepareDraftHands(playerCount: playerCount)
        
        // Then
        XCTAssertEqual(hands.count, playerCount)
    }
    
    func testPrepareDraftHands_EachHandShouldHaveThreeCards() {
        // Given
        let playerCount = 5
        
        // When
        let hands = sut.prepareDraftHands(playerCount: playerCount)
        
        // Then
        for hand in hands {
            XCTAssertEqual(hand.count, Constants.Game.cardsPerPlayerForDraft)
        }
    }
    
    func testPrepareDraftHands_ShouldNotDuplicateCards() {
        // Given
        let playerCount = 4
        
        // When
        let hands = sut.prepareDraftHands(playerCount: playerCount)
        
        // Then - All cards should be unique
        var allCardIds: Set<String> = []
        for hand in hands {
            for card in hand {
                let cardId = "\(card.type.rawValue)_\(card.number)"
                XCTAssertFalse(allCardIds.contains(cardId), "Duplicate card found: \(cardId)")
                allCardIds.insert(cardId)
            }
        }
    }
    
    // MARK: - #10 Card Selection Tests
    
    func testSelectCard_WithValidIndex_ShouldReturnKeptAndToPass() {
        // Given
        let hand = [
            NinjaCard(type: .spy, number: 1),
            NinjaCard(type: .hermit, number: 1),
            NinjaCard(type: .blindAssassin, number: 1)
        ]
        
        // When - Select the hermit (index 1)
        let result = sut.selectCard(currentHand: hand, selectedIndex: 1)
        
        // Then
        XCTAssertEqual(result.kept.type, .hermit)
        XCTAssertEqual(result.toPass.count, 2)
        XCTAssertFalse(result.toPass.contains { $0.type == .hermit })
    }
    
    func testSelectCard_WithInvalidIndex_ShouldDefaultToFirstCard() {
        // Given
        let hand = [
            NinjaCard(type: .spy, number: 1),
            NinjaCard(type: .hermit, number: 1)
        ]
        
        // When - Invalid index
        let result = sut.selectCard(currentHand: hand, selectedIndex: 99)
        
        // Then - Should default to first card
        XCTAssertEqual(result.kept.type, .spy)
        XCTAssertEqual(result.toPass.count, 1)
    }
    
    func testSelectCard_WithNegativeIndex_ShouldDefaultToFirstCard() {
        // Given
        let hand = [
            NinjaCard(type: .spy, number: 1),
            NinjaCard(type: .hermit, number: 1)
        ]
        
        // When - Negative index
        let result = sut.selectCard(currentHand: hand, selectedIndex: -1)
        
        // Then - Should default to first card
        XCTAssertEqual(result.kept.type, .spy)
    }
    
    // MARK: - #11 Draft Rounds Calculation
    
    func testCalculateDraftRounds_WithDefaultHandSize_ShouldReturnTwo() {
        // Given - Default is 3 cards per player
        
        // When
        let rounds = sut.calculateDraftRounds()
        
        // Then - 3 cards -> 2 rounds (keep 1 each, end with 2)
        XCTAssertEqual(rounds, 2)
    }
    
    func testCalculateDraftRounds_WithCustomHandSize_ShouldCalculateCorrectly() {
        // Given
        let handSize = 5
        
        // When
        let rounds = sut.calculateDraftRounds(initialHandSize: handSize)
        
        // Then - 5 cards -> 4 rounds
        XCTAssertEqual(rounds, 4)
    }
    
    // MARK: - #12 Direction and Next Player Tests
    
    func testIsClockwise_OddRound_ShouldBeClockwise() {
        XCTAssertTrue(sut.isClockwise(round: 1))
        XCTAssertTrue(sut.isClockwise(round: 3))
        XCTAssertTrue(sut.isClockwise(round: 5))
    }
    
    func testIsClockwise_EvenRound_ShouldBeCounterClockwise() {
        XCTAssertFalse(sut.isClockwise(round: 2))
        XCTAssertFalse(sut.isClockwise(round: 4))
        XCTAssertFalse(sut.isClockwise(round: 6))
    }
    
    func testNextPlayerIndex_Clockwise_ShouldIncrease() {
        // Given - 4 players, clockwise
        let playerCount = 4
        
        // When/Then
        XCTAssertEqual(sut.nextPlayerIndex(currentIndex: 0, playerCount: playerCount, clockwise: true), 1)
        XCTAssertEqual(sut.nextPlayerIndex(currentIndex: 1, playerCount: playerCount, clockwise: true), 2)
        XCTAssertEqual(sut.nextPlayerIndex(currentIndex: 2, playerCount: playerCount, clockwise: true), 3)
        XCTAssertEqual(sut.nextPlayerIndex(currentIndex: 3, playerCount: playerCount, clockwise: true), 0) // Wrap around
    }
    
    func testNextPlayerIndex_CounterClockwise_ShouldDecrease() {
        // Given - 4 players, counter-clockwise
        let playerCount = 4
        
        // When/Then
        XCTAssertEqual(sut.nextPlayerIndex(currentIndex: 0, playerCount: playerCount, clockwise: false), 3) // Wrap around
        XCTAssertEqual(sut.nextPlayerIndex(currentIndex: 1, playerCount: playerCount, clockwise: false), 0)
        XCTAssertEqual(sut.nextPlayerIndex(currentIndex: 2, playerCount: playerCount, clockwise: false), 1)
        XCTAssertEqual(sut.nextPlayerIndex(currentIndex: 3, playerCount: playerCount, clockwise: false), 2)
    }
}
