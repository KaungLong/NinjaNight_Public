//
//  ReactionResolver.swift
//  NinjaNight
//
//  反制牌結算邏輯（純同步，無 Firebase 依賴）
//  職責：在玩家回應反制牌後，計算攻擊的最終結果。
//  呼叫端：ActionSubPhaseHandler.handleCounterAttackReaction
//           JoninPhaseHandler.handleKillDecision

import Foundation

nonisolated struct ReactionResolver: Sendable {

    init() {}

    // MARK: - Finalization（攻擊結算）

    /// 完成行動（收到反應後執行）
    /// - Parameters:
    ///   - action: 原始行動
    ///   - gameState: 遊戲狀態
    ///   - reaction: 玩家反應（接受/拒絕/額外數據）
    func finalize(action: PlayerAction, gameState: GameState, reaction: SubmissionData.ReactionData?) -> ActionResult {
        switch action.cardType {
        case .blindAssassin:
            return finalizeBlindAssassin(action: action, gameState: gameState, reaction: reaction)
        case .jonin:
            return finalizeJonin(action: action, gameState: gameState, reaction: reaction)
        default:
            return ActionResult(success: false, description: "此牌型不支援 finalize 結算")
        }
    }

    // MARK: - Private: Card-specific Finalization

    private func finalizeBlindAssassin(
        action: PlayerAction,
        gameState: GameState,
        reaction: SubmissionData.ReactionData?
    ) -> ActionResult {
        return finalizeAttack(action: action, gameState: gameState, reaction: reaction, logName: "Blind Assassin")
    }

    private func finalizeJonin(
        action: PlayerAction,
        gameState: GameState,
        reaction: SubmissionData.ReactionData?
    ) -> ActionResult {
        return finalizeAttack(action: action, gameState: gameState, reaction: reaction, logName: "Jonin")
    }

    // MARK: - Shared Attack Finalization

    /// 統一處理攻擊型卡牌的反制結算（盲眼刺客 / 上忍共用）
    private func finalizeAttack(
        action: PlayerAction,
        gameState: GameState,
        reaction: SubmissionData.ReactionData?,
        logName: String
    ) -> ActionResult {
        guard let targetId = action.targetId,
              let target = gameState.player(byId: targetId) else {
            return ActionResult(success: false, description: "無效的目標")
        }

        let counterResult = resolveCounterResponse(reaction: reaction, target: target)

        var result = ActionResult(
            success: true,
            description: counterResult.description(targetName: target.displayName)
        )
        result.killResult = counterResult.toKillResult(targetId: targetId)

        DomainLog.game("\(logName) finalized: \(counterResult)")
        return result
    }

    // MARK: - Counter Response

    private enum CounterResult {
        case noCounter
        case martyrUsed
        case reflectorUsed

        func description(targetName: String) -> String {
            switch self {
            case .noCounter:     return "成功擊殺 \(targetName)"
            case .martyrUsed:    return "\(targetName) 使用殉道者，獲得榮譽標記後死亡"
            case .reflectorUsed: return "\(targetName) 使用還施僧，反殺攻擊者！"
            }
        }

        func toKillResult(targetId: String) -> KillResult {
            switch self {
            case .noCounter:
                return KillResult(targetId: targetId, success: true, wasCountered: false)
            case .martyrUsed:
                return KillResult(
                    targetId: targetId, success: true, wasCountered: true,
                    counterPlayerId: targetId, counterType: .martyr, attackerKilled: false
                )
            case .reflectorUsed:
                return KillResult(
                    targetId: targetId, success: false, wasCountered: true,
                    counterPlayerId: targetId, counterType: .reflector, attackerKilled: true
                )
            }
        }
    }

    private func resolveCounterResponse(
        reaction: SubmissionData.ReactionData?,
        target: Player
    ) -> CounterResult {
        guard let reaction = reaction, reaction.accept else {
            return .noCounter
        }

        if let counterTypeStr = reaction.data?["counterType"],
           let counterType = NinjaCardType(rawValue: counterTypeStr) {
            switch counterType {
            case .reflector: return .reflectorUsed
            case .martyr:    return .martyrUsed
            default:
                DomainLog.warning("⚠️ [Counter] Unknown counter type: \(counterTypeStr)")
                return .noCounter
            }
        }

        // 舊邏輯兼容
        if target.hasReflector { return .reflectorUsed }
        if target.hasMartyr    { return .martyrUsed }
        return .noCounter
    }
}
