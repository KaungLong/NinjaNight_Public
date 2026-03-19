//
//  FactionCard.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - FactionCard

/// 流派牌
/// 遊戲開始時分配給每位玩家，決定其陣營歸屬
nonisolated struct FactionCard: Codable, Sendable, Equatable, Hashable {
    let faction: Faction
    let number: Int  // 1-5, 浪人為 0
    
    // MARK: - Initialization
    
    init(faction: Faction, number: Int) {
        self.faction = faction
        self.number = number
    }
}

// MARK: - FactionCard Extensions

nonisolated extension FactionCard {
    /// 顯示文字
    var displayText: String {
        if faction == .ronin {
            return "\(faction.emoji) 浪人"
        }
        return "\(faction.emoji) \(faction.displayName) \(number)"
    }
    
    /// 是否為浪人
    var isRonin: Bool {
        faction == .ronin
    }
    
    /// 轉換為 PlayerFaction（用於 Firebase 同步和 Log）
    var asPlayerFaction: PlayerFaction {
        PlayerFaction(type: faction.rawValue, number: number)
    }
}

// MARK: - FactionCard Generation

nonisolated extension FactionCard {
    /// 根據玩家人數生成流派牌組
    /// - Parameter playerCount: 玩家人數 (4-11)
    /// - Returns: 流派牌陣列
    static func generateDeck(playerCount: Int) -> [FactionCard] {
        guard playerCount >= 4 && playerCount <= 11 else {
            return []
        }
        
        var cards: [FactionCard] = []
        let hasRonin = playerCount % 2 == 1
        let pairCount = hasRonin ? (playerCount - 1) / 2 : playerCount / 2
        
        // 蓮花派: 數字 1 到 pairCount
        for number in 1...pairCount {
            cards.append(FactionCard(faction: .lotus, number: number))
        }
        
        // 仙鶴派: 數字 1 到 pairCount
        for number in 1...pairCount {
            cards.append(FactionCard(faction: .crane, number: number))
        }
        
        // 如果是奇數人數，加入浪人
        if hasRonin {
            cards.append(FactionCard(faction: .ronin, number: 0))
        }
        
        return cards.shuffled()
    }
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension FactionCard {
    static func mock(faction: Faction = .lotus, number: Int = 1) -> FactionCard {
        FactionCard(faction: faction, number: number)
    }
}
#endif
