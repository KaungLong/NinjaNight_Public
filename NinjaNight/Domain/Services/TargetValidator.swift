//
//  TargetValidator.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/2/2.
//

import Foundation

// MARK: - CardEffect

/// 卡牌效果類型（用於目標驗證）
enum CardEffect: Sendable, Equatable, Hashable {
    // 情報牌
    case spy              // 密探：查看流派牌
    case hermit           // 隱士：查看流派牌 + 一張忍者牌
    
    // 攻擊牌
    case blindAssassin    // 盲眼刺客：擊殺
    case jonin            // 上忍：查看流派牌 + 可選擊殺
    
    // 騙徒效果
    case trickster(TricksterEffect)
    
    // 反制牌
    case martyr           // 殉道者：自己（被攻擊時）
    case reflector        // 還施僧：自己（被攻擊時）
    
    /// 是否需要選擇目標
    var requiresTarget: Bool {
        switch self {
        case .spy, .hermit, .blindAssassin, .jonin:
            return true
        case .trickster(let effect):
            return effect.requiresTarget
        case .martyr, .reflector:
            return false  // 反制牌目標是自己
        }
    }
    
    /// 是否允許選擇自己作為目標
    var allowsSelfTarget: Bool {
        switch self {
        case .martyr, .reflector:
            return true  // 反制牌目標是自己
        case .trickster(let effect):
            // 百變者可以選自己為交換目標
            return effect == .shapeshifter
        default:
            return false
        }
    }
}

// MARK: - GameContext

/// 遊戲上下文（用於目標驗證）
struct GameContext: Sendable {
    let players: [Player]
    let currentPlayerId: String
    let honorTokens: [String: Int]  // playerId -> token count
    
    /// 查找玩家
    func player(_ id: String) -> Player? {
        players.first { $0.id == id }
    }
    
    /// 獲取玩家的榮譽標記數量
    func tokenCount(for playerId: String) -> Int {
        honorTokens[playerId] ?? 0
    }
    
    init(
        players: [Player],
        currentPlayerId: String,
        honorTokens: [String: Int] = [:]
    ) {
        self.players = players
        self.currentPlayerId = currentPlayerId
        self.honorTokens = honorTokens
    }
}

// MARK: - TargetValidator Protocol

/// 目標驗證器協議
protocol TargetValidator: Sendable {
    /// 獲取所有合法目標
    /// - Parameters:
    ///   - effect: 卡牌效果
    ///   - playerId: 使用卡牌的玩家 ID
    ///   - context: 遊戲上下文
    /// - Returns: 合法目標玩家列表
    func validTargets(
        for effect: CardEffect,
        from playerId: String,
        in context: GameContext
    ) -> [Player]
    
    /// 檢查特定目標是否合法
    /// - Parameters:
    ///   - targetId: 目標玩家 ID
    ///   - effect: 卡牌效果
    ///   - playerId: 使用卡牌的玩家 ID
    ///   - context: 遊戲上下文
    /// - Returns: 是否可以選擇該目標
    func canTarget(
        _ targetId: String,
        for effect: CardEffect,
        from playerId: String,
        in context: GameContext
    ) -> Bool
}
