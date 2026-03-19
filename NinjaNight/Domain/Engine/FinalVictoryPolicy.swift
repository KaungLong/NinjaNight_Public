//
//  FinalVictoryPolicy.swift
//  NinjaNight
//
//  最終勝利判定純邏輯（從 ScoringHandler 提取，可單元測試）
//  職責：根據玩家分數與標記數判定最終勝利者
//
//  TDD：本檔案由 FinalVictoryPolicyTests 驅動建立
//
//  優先順序：
//    1. 總分 ≥ 10 才具備資格
//    2. 最高分者優先
//    3. 同分時標記數較少者勝
//    4. 同分同標記數 → 並列獲勝

import Foundation

/// 最終勝利判定所需的玩家分數資料
nonisolated struct PlayerFinalScore {
    let playerId: String
    let totalScore: Int
    let tokenCount: Int
}

/// 最終勝利判定純邏輯策略
nonisolated enum FinalVictoryPolicy {

    /// 判定最終勝利者
    /// - Parameter scores: 所有玩家的分數資料
    /// - Returns: 勝利者 ID 陣列（可能並列，無人達標時回傳空陣列）
    static func determineWinners(_ scores: [PlayerFinalScore]) -> [String] {
        // 1. 篩選達到 10 分或以上的玩家
        let qualified = scores.filter { $0.totalScore >= 10 }
        guard !qualified.isEmpty else { return [] }

        // 2. 找最高分
        let maxScore = qualified.map { $0.totalScore }.max()!
        let highestScorers = qualified.filter { $0.totalScore == maxScore }

        // 3. 同分時取標記數最少者
        let minTokenCount = highestScorers.map { $0.tokenCount }.min()!
        return highestScorers
            .filter { $0.tokenCount == minTokenCount }
            .map { $0.playerId }
    }
}
