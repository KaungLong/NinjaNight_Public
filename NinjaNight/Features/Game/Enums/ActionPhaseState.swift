//
//  ActionPhaseState.swift
//  NinjaNight
//
//  統一行動階段執行路由狀態
//  取代 executionContent / executionButtons 中的 7+ 層 if-else
//

import Foundation

// MARK: - ActionPhaseState

/// 行動執行階段的統一路由狀態
/// 由 GameViewModel 的多個 @Published 屬性計算而來，
/// 確保 executionContent 和 executionButtons 始終同步顯示正確的 UI
enum ExecutionPhaseState: Equatable {
    
    // MARK: - 互動：需要「我」操作
    
    /// 我被攻擊，需要確認（反制牌）
    case underAttack(attackerId: String)
    
    /// 上忍擊殺決策（我是上忍，決定是否擊殺）
    case killDecision(targetId: String)
    
    /// 搗蛋鬼揭示選擇（保密 or 公開）
    case troublemakerReveal(pendingData: [String: String]?)
    
    /// 靈魂商販互動（多步驟流程）
    case soulTraderInteraction(pendingData: [String: String]?, interactionType: InteractionType)
    
    /// 掘墓人互動（選牌/使用）
    case gravediggerInteraction(pendingData: [String: String]?, interactionType: InteractionType)
    
    /// 百變者互動（確認交換）
    case shapeshifterInteraction(pendingData: [String: String]?)

    /// 輪到我選擇目標
    case selectingTarget
    
    /// 我的揭示結果需要確認
    case myRevealResult(info: RevealedInfo)
    
    // MARK: - 等待：其他玩家操作中
    
    /// 其他玩家正在決定擊殺
    case waitingForKillDecision(attackerName: String)
    
    /// 其他玩家被攻擊，等待回應
    case waitingForCounterAttack(targetName: String)
    
    /// 等待其他玩家選擇目標
    case waitingForTargetSelection(actorName: String)
    
    /// 等待其他玩家確認揭示結果
    case waitingForRevealConfirmation
    
    /// 一般等待（無特殊 context）
    case waiting
    
    // MARK: - Equatable
    
    /// 自訂 Equatable（忽略 pendingData 的字典比較細節）
    static func == (lhs: ExecutionPhaseState, rhs: ExecutionPhaseState) -> Bool {
        switch (lhs, rhs) {
        case (.underAttack(let a), .underAttack(let b)):
            return a == b
        case (.killDecision(let a), .killDecision(let b)):
            return a == b
        case (.troublemakerReveal, .troublemakerReveal):
            return true
        case (.soulTraderInteraction(_, let a), .soulTraderInteraction(_, let b)):
            return a == b
        case (.gravediggerInteraction(_, let a), .gravediggerInteraction(_, let b)):
            return a == b
        case (.shapeshifterInteraction, .shapeshifterInteraction):
            return true
        case (.selectingTarget, .selectingTarget):
            return true
        case (.myRevealResult, .myRevealResult):
            return true
        case (.waitingForKillDecision(let a), .waitingForKillDecision(let b)):
            return a == b
        case (.waitingForCounterAttack(let a), .waitingForCounterAttack(let b)):
            return a == b
        case (.waitingForTargetSelection(let a), .waitingForTargetSelection(let b)):
            return a == b
        case (.waitingForRevealConfirmation, .waitingForRevealConfirmation):
            return true
        case (.waiting, .waiting):
            return true
        default:
            return false
        }
    }
}
