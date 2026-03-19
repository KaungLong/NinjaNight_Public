//
//  ExecutionPhaseCalculator.swift
//  NinjaNight
//

import Foundation

// MARK: - ExecutionPhaseCalculator

/// 純靜態計算器，根據執行階段的各狀態欄位回傳 ExecutionPhaseState
/// 零副作用，完全可單元測試
enum ExecutionPhaseCalculator {

    // MARK: - Context

    struct Context {
        /// currentPlayer?.id（玩家不存在時為 nil）
        let localPlayerId: String?
        let pendingInteraction: PendingInteraction?
        let revealedInfo: RevealedInfo?
        let currentExecution: CurrentExecution?
        let hasSubmittedTarget: Bool
        let needsMyAction: Bool
        let isRevealConfirmationReady: Bool
        let players: [Player]
    }

    // MARK: - Calculate

    nonisolated static func calculate(_ ctx: Context) -> ExecutionPhaseState {
        let myId = ctx.localPlayerId

        // 1. 我被攻擊
        if let pending = ctx.pendingInteraction,
           pending.type == .counterAttack,
           pending.toPlayerId == myId {
            return .underAttack(attackerId: pending.fromPlayerId)
        }

        // 2. 上忍擊殺決策（我是攻擊者）
        if let pending = ctx.pendingInteraction,
           pending.type == .killDecision,
           pending.fromPlayerId == myId {
            return .killDecision(targetId: pending.toPlayerId)
        }

        // 3. 其他人的擊殺決策（等待）
        if let pending = ctx.pendingInteraction,
           pending.type == .killDecision {
            let name = ctx.players.first { $0.id == pending.fromPlayerId }?.displayName ?? "未知"
            return .waitingForKillDecision(attackerName: name)
        }

        // 4. 其他人被攻擊（等待）
        if let pending = ctx.pendingInteraction,
           pending.type == .counterAttack {
            let name = ctx.players.first { $0.id == pending.toPlayerId }?.displayName ?? "未知"
            return .waitingForCounterAttack(targetName: name)
        }

        // 5. 搗蛋鬼揭示
        if let pending = ctx.pendingInteraction,
           pending.type == .confirmReveal,
           pending.fromPlayerId == myId {
            return .troublemakerReveal(pendingData: pending.data)
        }

        // 6. 靈魂商販
        if let pending = ctx.pendingInteraction,
           [.soulTraderChoice, .soulTraderViewFaction, .soulTraderViewTokens, .soulTraderSelectMyToken].contains(pending.type),
           pending.fromPlayerId == myId {
            return .soulTraderInteraction(pendingData: pending.data, interactionType: pending.type)
        }

        // 7. 掘墓人
        if let pending = ctx.pendingInteraction,
           [.gravediggerChoice, .gravediggerAction].contains(pending.type),
           pending.fromPlayerId == myId {
            return .gravediggerInteraction(pendingData: pending.data, interactionType: pending.type)
        }

        // 8. 百變者
        if let pending = ctx.pendingInteraction,
           pending.type == .shapeshifterConfirm,
           pending.fromPlayerId == myId {
            return .shapeshifterInteraction(pendingData: pending.data)
        }

        // 9. 輪到我選目標
        if isMyTurnToSelectTarget(ctx) {
            return .selectingTarget
        }

        // 10. 揭示結果（我的 / 其他人的）
        if let revealed = ctx.revealedInfo {
            if ctx.needsMyAction && ctx.isRevealConfirmationReady {
                return .myRevealResult(info: revealed)
            } else {
                return .waitingForRevealConfirmation
            }
        }

        // 11. 等待其他玩家選擇目標
        if let execution = ctx.currentExecution {
            let name = ctx.players.first { $0.id == execution.playerId }?.displayName ?? "Unknown"
            return .waitingForTargetSelection(actorName: name)
        }

        // 12. 一般等待
        return .waiting
    }

    // MARK: - Private

    private nonisolated static func isMyTurnToSelectTarget(_ ctx: Context) -> Bool {
        guard ctx.pendingInteraction == nil else { return false }
        guard ctx.revealedInfo == nil else { return false }
        guard !ctx.hasSubmittedTarget else { return false }
        guard let execution = ctx.currentExecution else { return false }
        return execution.playerId == ctx.localPlayerId
    }
}
