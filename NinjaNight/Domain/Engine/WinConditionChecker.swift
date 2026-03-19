//
//  WinConditionChecker.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - WinConditionChecker

/// 勝負判定器
/// 負責判定各種勝利條件
nonisolated struct WinConditionChecker: Sendable {
    
    // MARK: - Initialization
    
    init() {}
    
    // MARK: - Main Win Condition
    
    /// 比較兩派存活者的最小數字來決定勝負
    /// - Parameters:
    ///   - lotusSurvivors: 蓮花派存活者的數字
    ///   - craneSurvivors: 仙鶴派存活者的數字
    /// - Returns: 獲勝的陣營
    func determineWinner(lotusSurvivors: [Int], craneSurvivors: [Int]) -> Faction {
        let lotusSorted = lotusSurvivors.sorted()
        let craneSorted = craneSurvivors.sorted()
        
        // 如果一方全滅，另一方獲勝
        if lotusSorted.isEmpty && !craneSorted.isEmpty {
            return .crane
        }
        if craneSorted.isEmpty && !lotusSorted.isEmpty {
            return .lotus
        }
        if lotusSorted.isEmpty && craneSorted.isEmpty {
            // 雙方全滅，平手處理 (預設蓮花派)
            return .lotus
        }
        
        // 比較最小數字
        for i in 0..<max(lotusSorted.count, craneSorted.count) {
            let lotusNum = i < lotusSorted.count ? lotusSorted[i] : Int.max
            let craneNum = i < craneSorted.count ? craneSorted[i] : Int.max
            
            if lotusNum < craneNum {
                return .lotus
            } else if craneNum < lotusNum {
                return .crane
            }
            // 相同則比較下一個
        }
        
        // 完全相同，蓮花派獲勝
        return .lotus
    }
    
    // MARK: - Special Win Conditions
    
    /// 檢查首腦牌勝利
    /// - Parameter players: 所有玩家
    /// - Returns: 如果有首腦牌持有者存活，回傳該陣營；否則回傳 nil
    func checkMastermindVictory(players: [Player]) -> Faction? {
        for player in players where player.isAlive {
            if player.hasMastermind, let faction = player.factionCard?.faction {
                // 浪人持有首腦：浪人獨自獲勝
                // 其他陣營持有首腦：該陣營獲勝
                return faction
            }
        }
        return nil
    }
    
    /// 檢查浪人勝利
    /// - Parameter players: 所有玩家
    /// - Returns: 浪人是否存活並獲得榮譽
    func checkRoninVictory(players: [Player]) -> Bool {
        players.contains { player in
            player.isAlive && player.factionCard?.faction == .ronin
        }
    }
    
    // MARK: - Honor Calculation
    
    /// 計算榮譽點數
    /// - Parameters:
    ///   - players: 所有玩家
    ///   - winningFaction: 獲勝陣營
    /// - Returns: 每位玩家的榮譽點數
    func calculateHonorPoints(players: [Player], winningFaction: Faction) -> [String: Int] {
        var honorPoints: [String: Int] = [:]
        
        for player in players {
            var points = 0
            
            guard let faction = player.factionCard?.faction else {
                honorPoints[player.id] = 0
                continue
            }
            
            // 浪人存活
            if faction == .ronin && player.isAlive {
                points += Constants.Game.roninSurviveHonorPoints
            }
            // 獲勝陣營
            else if faction == winningFaction {
                points += Constants.Game.winHonorPoints
            }
            // 存活獎勵
            else if player.isAlive {
                points += Constants.Game.surviveHonorPoints
            }
            
            honorPoints[player.id] = points
        }
        
        return honorPoints
    }
}
