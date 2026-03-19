//
//  ServiceIntegrationTests.swift
//  NinjaNightTests
//
//  Created by Claude on 2026/02/10.
//  簡化的服務集成測試
//

import XCTest
@testable import NinjaNight

@MainActor
final class ServiceIntegrationTests: XCTestCase {

    // MARK: - HonorToken 邏輯測試

    func testHonorTokenPool_Initialization() {
        // Given
        let pool = HonorTokenPool()

        // Then
        XCTAssertEqual(pool.totalRemaining, 30, "初始化應該有 30 個標記")
        XCTAssertFalse(pool.isEmpty, "初始化的池不應該是空的")
    }

    func testHonorTokenPool_Draw() {
        // Given
        var pool = HonorTokenPool()

        // When
        let token = pool.draw()

        // Then
        XCTAssertNotNil(token, "應該能抽取標記")
        XCTAssertTrue([2, 3, 4].contains(token!.value.rawValue), "標記分數應該在 2-4 之間")
        XCTAssertEqual(pool.totalRemaining, 29, "抽取後應該剩 29 個")
    }

    func testHonorTokenPool_DrawAll() {
        // Given
        var pool = HonorTokenPool()

        // When: 抽取所有標記
        var drawnCount = 0
        while let _ = pool.draw() {
            drawnCount += 1
        }

        // Then
        XCTAssertEqual(drawnCount, 30, "應該能抽取 30 個標記")
        XCTAssertTrue(pool.isEmpty, "抽完後池應該是空的")
        XCTAssertNil(pool.draw(), "空池應該返回 nil")
    }

    func testHonorToken_ScoreCalculation() {
        // Given
        let token2 = HonorToken(value: .two)
        let token3 = HonorToken(value: .three)
        let token4 = HonorToken(value: .four)

        // Then
        XCTAssertEqual(token2.value.rawValue, 2)
        XCTAssertEqual(token3.value.rawValue, 3)
        XCTAssertEqual(token4.value.rawValue, 4)
    }

    // MARK: - PlayerHonorTokens 邏輯測試

    func testPlayerHonorTokens_Initialization() {
        // Given
        let playerTokens = PlayerHonorTokens()

        // Then
        XCTAssertEqual(playerTokens.count, 0)
        XCTAssertEqual(playerTokens.totalScore, 0)
        XCTAssertFalse(playerTokens.hasWon)
    }

    func testPlayerHonorTokens_AddTokens() {
        // Given
        var playerTokens = PlayerHonorTokens()

        // When
        playerTokens.add(HonorToken(value: .two))
        playerTokens.add(HonorToken(value: .three))
        playerTokens.add(HonorToken(value: .four))

        // Then
        XCTAssertEqual(playerTokens.count, 3)
        XCTAssertEqual(playerTokens.totalScore, 9)
    }

    func testPlayerHonorTokens_WinCondition() {
        // Given
        var playerTokens = PlayerHonorTokens()

        // When: 添加足夠分數達到勝利條件
        playerTokens.add(HonorToken(value: .four))
        playerTokens.add(HonorToken(value: .four))
        playerTokens.add(HonorToken(value: .three))

        // Then
        XCTAssertEqual(playerTokens.totalScore, 11)
        XCTAssertTrue(playerTokens.hasWon, "達到 10 分應該獲勝")
    }

    func testPlayerHonorTokens_RemoveToken() {
        // Given
        var playerTokens = PlayerHonorTokens()
        let token1 = HonorToken(value: .two)
        let token2 = HonorToken(value: .three)

        playerTokens.add(token1)
        playerTokens.add(token2)

        // When
        let removed = playerTokens.remove(tokenId: token1.id)

        // Then
        XCTAssertNotNil(removed)
        XCTAssertEqual(removed?.id, token1.id)
        XCTAssertEqual(playerTokens.count, 1)
        XCTAssertEqual(playerTokens.totalScore, 3)
    }

    // MARK: - GameLogEntry 邏輯測試

    func testGameLogEntry_Creation() {
        // Given
        let entry = GameLogEntry.phaseStarted(phase: "遊戲開始")

        // Then
        XCTAssertNotNil(entry.id)
        XCTAssertEqual(entry.type, .phaseStarted)
        XCTAssertTrue(entry.message.contains("遊戲開始"))
        XCTAssertFalse(entry.isHighlight)
    }

    func testGameLogEntry_HighlightLog() {
        // Given
        let entry = GameLogEntry.playerKilled(
            actorId: "player_1",
            actorName: "玩家1",
            targetId: "player_2",
            targetName: "玩家2"
        )

        // Then
        XCTAssertTrue(entry.isHighlight, "擊殺日誌應該是高亮的")
        XCTAssertEqual(entry.type, .playerKilled)
    }

    // MARK: - NinjaCard 邏輯測試

    func testNinjaCard_Creation() {
        // Given
        let card = NinjaCard(type: .spy, number: 1)

        // Then
        XCTAssertNotNil(card.id)
        XCTAssertEqual(card.type, .spy)
        XCTAssertEqual(card.number, 1)
    }

    func testNinjaCard_CardTypes() {
        // Given & When
        let activeCards = NinjaCardType.activeCards
        let specialCards = NinjaCardType.specialCards

        // Then
        XCTAssertEqual(activeCards.count, 5, "應該有 5 種主動牌")
        XCTAssertEqual(specialCards.count, 3, "應該有 3 種特殊牌")

        // 驗證主動牌
        XCTAssertTrue(activeCards.contains(.spy))
        XCTAssertTrue(activeCards.contains(.hermit))
        XCTAssertTrue(activeCards.contains(.trickster))
        XCTAssertTrue(activeCards.contains(.blindAssassin))
        XCTAssertTrue(activeCards.contains(.jonin))

        // 驗證特殊牌
        XCTAssertTrue(specialCards.contains(.mastermind))
        XCTAssertTrue(specialCards.contains(.martyr))
        XCTAssertTrue(specialCards.contains(.reflector))
    }

    func testNinjaCard_IsActiveCard() {
        // Given
        let spyCard = NinjaCard(type: .spy, number: 1)
        let mastermindCard = NinjaCard(type: .mastermind, number: 1)
        let martyrCard = NinjaCard(type: .martyr, number: 1)

        // Then
        XCTAssertTrue(spyCard.type.isActiveCard, "密探是主動牌")
        XCTAssertFalse(mastermindCard.type.isActiveCard, "首腦不是主動牌")
        XCTAssertFalse(martyrCard.type.isActiveCard, "殉道者不是主動牌")
    }

    func testNinjaCard_IsCounterCard() {
        // Given
        let martyrCard = NinjaCard(type: .martyr, number: 1)
        let reflectorCard = NinjaCard(type: .reflector, number: 1)
        let spyCard = NinjaCard(type: .spy, number: 1)

        // Then
        XCTAssertTrue(martyrCard.type.isCounterCard, "殉道者是反制牌")
        XCTAssertTrue(reflectorCard.type.isCounterCard, "還施僧是反制牌")
        XCTAssertFalse(spyCard.type.isCounterCard, "密探不是反制牌")
    }

    // MARK: - Helper Methods 邏輯測試

    func testParseHonorTokens_StandardFormat() {
        // Given
        let tokenData: [String: Any] = [
            "honorTokens": [
                ["id": UUID().uuidString, "value": 2],
                ["id": UUID().uuidString, "value": 3]
            ]
        ]

        // When
        let tokens = FirebaseGameSessionGateway.parseHonorTokens(from: tokenData)

        // Then
        XCTAssertEqual(tokens.count, 2, "應該解析出 2 個標記")
    }

    func testParseHonorTokens_AlternativeFormat() {
        // Given: [Any] 格式
        let tokenId1 = UUID().uuidString
        let tokenId2 = UUID().uuidString

        let tokenData: [String: Any] = [
            "honorTokens": [
                ["id": tokenId1, "value": 2] as [String: Any],
                ["id": tokenId2, "value": 3] as [String: Any]
            ] as [Any]
        ]

        // When
        let tokens = FirebaseGameSessionGateway.parseHonorTokens(from: tokenData)

        // Then
        XCTAssertEqual(tokens.count, 2, "應該支援 [Any] 格式")
    }

    func testParseHonorTokens_EmptyData() {
        // Given
        let tokenData: [String: Any] = [:]

        // When
        let tokens = FirebaseGameSessionGateway.parseHonorTokens(from: tokenData)

        // Then
        XCTAssertEqual(tokens.count, 0, "空資料應該返回空陣列")
    }

    func testExtractPlayerData_DirectData() {
        // Given
        let playerData: [String: Any] = [
            "name": "Player 1",
            "honorTokens": []
        ]

        // When
        let extracted = FirebaseGameSessionGateway.extractPlayerData(from: playerData, playerId: "player_1")

        // Then
        XCTAssertEqual(extracted["name"] as? String, "Player 1")
    }

    func testExtractPlayerData_ParentNode() {
        // Given: Firebase cache 返回父節點
        let parentData: [String: Any] = [
            "player_1": [
                "name": "Player 1",
                "honorTokens": []
            ],
            "player_2": [
                "name": "Player 2",
                "honorTokens": []
            ]
        ]

        // When
        let extracted = FirebaseGameSessionGateway.extractPlayerData(from: parentData, playerId: "player_1")

        // Then
        XCTAssertEqual(extracted["name"] as? String, "Player 1", "應該從父節點提取正確的玩家資料")
    }
}
