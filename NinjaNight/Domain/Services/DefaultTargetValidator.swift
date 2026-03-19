//
//  DefaultTargetValidator.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/2/2.
//

import Foundation

// MARK: - DefaultTargetValidator

/// 預設目標驗證器實現
final class DefaultTargetValidator: TargetValidator {
    
    // MARK: - TargetValidator Protocol
    
    func validTargets(
        for effect: CardEffect,
        from playerId: String,
        in context: GameContext
    ) -> [Player] {
        // 基礎過濾：存活 + 自己（根據效果決定）
        var candidates = context.players.filter { player in
            // 必須存活
            guard player.isAlive else { return false }
            
            // 檢查是否可以選自己
            if player.id == playerId {
                return effect.allowsSelfTarget
            }
            
            return true
        }
        
        // 效果特定過濾
        candidates = applyEffectSpecificFilter(
            candidates,
            for: effect,
            from: playerId,
            in: context
        )
        
        return candidates
    }
    
    func canTarget(
        _ targetId: String,
        for effect: CardEffect,
        from playerId: String,
        in context: GameContext
    ) -> Bool {
        validTargets(for: effect, from: playerId, in: context)
            .contains { $0.id == targetId }
    }
    
    // MARK: - Private Helpers
    
    /// 應用效果特定的過濾邏輯
    private func applyEffectSpecificFilter(
        _ candidates: [Player],
        for effect: CardEffect,
        from playerId: String,
        in context: GameContext
    ) -> [Player] {
        switch effect {
        // 標準情報牌和攻擊牌：無額外過濾
        case .spy, .hermit, .blindAssassin, .jonin:
            return candidates
            
        // 騙徒效果
        case .trickster(let tricksterEffect):
            return applyTricksterFilter(
                candidates,
                effect: tricksterEffect,
                from: playerId,
                in: context
            )
            
        // 反制牌：無額外過濾（但已在 allowsSelfTarget 處理）
        case .martyr, .reflector:
            return candidates
        }
    }
    
    /// 應用騙徒效果的特定過濾邏輯
    private func applyTricksterFilter(
        _ candidates: [Player],
        effect: TricksterEffect,
        from playerId: String,
        in context: GameContext
    ) -> [Player] {
        switch effect {
        case .thief:
            // 竊賊：只能選榮譽標記比自己多的玩家
            let selfTokens = context.tokenCount(for: playerId)
            return candidates.filter { player in
                context.tokenCount(for: player.id) > selfTokens
            }
            
        case .shapeshifter, .troublemaker, .soulTrader, .judge:
            // 其他騙徒效果：標準過濾
            return candidates
            
        case .gravedigger:
            // 掘墓人：不選玩家，選棄牌堆的牌
            // 應該返回空列表（這個效果不應該使用 validTargets）
            return []
        }
    }
}
