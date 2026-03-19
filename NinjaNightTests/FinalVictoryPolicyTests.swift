//
//  FinalVictoryPolicyTests.swift
//  NinjaNightTests
//
//  最終勝利判定純邏輯測試 — 對應 spec/features/final_victory.feature
//  測試層：FinalVictoryPolicy.determineWinners（純同步，無 Firebase 依賴）
//
//  TDD Red → Green 順序：
//    1. 無人達標、單人達標、超過 10 分         ← 預期 GREEN（基礎邏輯簡單）
//    2. 同分取最高、三人達標                   ← 預期 GREEN
//    3. 同分比標記數少者勝                     ← 預期 RED（生產程式碼缺少此邏輯）
//    4. 同分同標記數，並列獲勝                  ← 預期 RED
//

import XCTest
@testable import NinjaNight

final class FinalVictoryPolicyTests: XCTestCase {

    // MARK: - Helper

    private func score(_ playerId: String, _ totalScore: Int, _ tokenCount: Int) -> PlayerFinalScore {
        PlayerFinalScore(playerId: playerId, totalScore: totalScore, tokenCount: tokenCount)
    }

    // MARK: - Rule: 觸發條件

    func test_determineWinners_noOneReaches10_returnsEmpty() {
        // final_victory.feature — 無人達到 10 分，遊戲繼續
        let scores = [score("A", 9, 3), score("B", 7, 2), score("C", 5, 1)]
        XCTAssertEqual(FinalVictoryPolicy.determineWinners(scores), [], "無人達標應回傳空陣列")
    }

    func test_determineWinners_singlePlayerReaches10_returnsWinner() {
        // 單一玩家達到恰好 10 分
        let scores = [score("A", 10, 2), score("B", 8, 3)]
        XCTAssertEqual(FinalVictoryPolicy.determineWinners(scores), ["A"])
    }

    func test_determineWinners_singlePlayerExceeds10_returnsWinner() {
        // 單一玩家超過 10 分（13 分）
        let scores = [score("A", 13, 3), score("B", 9, 2)]
        XCTAssertEqual(FinalVictoryPolicy.determineWinners(scores), ["A"])
    }

    // MARK: - Rule: 多人達標，依分數比較

    func test_determineWinners_multipleQualified_highestScoreWins() {
        // 玩家 A 11 分，玩家 B 10 分 → A 勝
        let scores = [score("A", 11, 3), score("B", 10, 4)]
        XCTAssertEqual(FinalVictoryPolicy.determineWinners(scores), ["A"])
    }

    func test_determineWinners_threeQualified_highestScoreWins() {
        // 三人達標：12、11、10 分 → A 勝
        let scores = [score("A", 12, 2), score("B", 11, 3), score("C", 10, 4)]
        XCTAssertEqual(FinalVictoryPolicy.determineWinners(scores), ["A"])
    }

    // MARK: - Rule: 同分，依標記數比較（數量少者勝）
    // ← 預期 RED：生產程式碼目前只比較分數，未實作此 tiebreaker

    func test_determineWinners_tiedScore_fewerTokensWins() {
        // A：10 分 2 枚，B：10 分 4 枚 → A 勝（標記少）
        let scores = [score("A", 10, 2), score("B", 10, 4)]
        XCTAssertEqual(
            FinalVictoryPolicy.determineWinners(scores), ["A"],
            "同分時標記數較少者應獲勝"
        )
    }

    func test_determineWinners_tiedScore_moreTokesLoses() {
        // A：10 分 5 枚，B：10 分 3 枚 → B 勝（標記少）
        let scores = [score("A", 10, 5), score("B", 10, 3)]
        XCTAssertEqual(
            FinalVictoryPolicy.determineWinners(scores), ["B"],
            "同分時標記數較多者不應獲勝"
        )
    }

    // MARK: - Rule: 同分同標記數，並列獲勝
    // ← 預期 RED：生產程式碼未實作並列邏輯

    func test_determineWinners_tiedScoreAndTokens_bothWin() {
        // A、B 各 10 分 3 枚 → 並列獲勝
        let scores = [score("A", 10, 3), score("B", 10, 3)]
        let winners = FinalVictoryPolicy.determineWinners(scores)
        XCTAssertEqual(winners.count, 2, "分數與標記數皆相同時應並列獲勝")
        XCTAssertTrue(winners.contains("A") && winners.contains("B"))
    }

    func test_determineWinners_threeWayTie_allWin() {
        // A、B、C 各 10 分 2 枚 → 三人並列
        let scores = [score("A", 10, 2), score("B", 10, 2), score("C", 10, 2)]
        let winners = FinalVictoryPolicy.determineWinners(scores)
        XCTAssertEqual(winners.count, 3)
        XCTAssertTrue(winners.contains("A") && winners.contains("B") && winners.contains("C"))
    }

    // MARK: - Edge Case: 混合場景

    func test_determineWinners_mixedScores_tiebreakerAppliesOnlyAmongHighest() {
        // A：11 分 5 枚，B：11 分 2 枚，C：10 分 1 枚
        // 最高分 11 的兩人中，B 標記少 → B 勝（C 被分數排除）
        let scores = [score("A", 11, 5), score("B", 11, 2), score("C", 10, 1)]
        XCTAssertEqual(FinalVictoryPolicy.determineWinners(scores), ["B"])
    }
}
