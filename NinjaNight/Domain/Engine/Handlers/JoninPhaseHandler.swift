//
//  JoninPhaseHandler.swift
//  NinjaNight
//
//  上忍子階段處理器
//  效果：查看一名玩家的流派牌，然後可選擇是否擊殺
//

import Foundation

// MARK: - JoninPhaseHandler

/// 上忍子階段處理器
/// 流程：查看流派牌 → 等待攻擊者決定 → 擊殺/放過 → (反制牌)
nonisolated final class JoninPhaseHandler: ActionSubPhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var subPhase: ActionSubPhase { .jonin }
    override var supportsCounterCard: Bool { true }  // 支援反制牌
    
    // MARK: - Override Methods
    
    override func executeCard(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        secondTargetId: String? = nil,
        context: PhaseContext
    ) async throws -> ActionResult {
        return try await ActionExecutor().executeJonin(
            card: card,
            playerId: playerId,
            targetId: targetId,
            context: context
        )
    }
    override func handleSubmission(
        playerId: String,
        submission: GameSubmission,
        context: PhaseContext
    ) async throws -> Bool {
        // 處理上忍擊殺決策
        if submission.type == .killDecision {
            try await handleKillDecision(
                playerId: playerId, submission: submission, context: context
            )
            // 統一回傳 true：呼叫者使用最新 progress + required.contains 防護
            // shouldKill 時 progress 已改為 requiring(targetId)，playerId 不在 required → 不覆寫
            // spare 時 progress 不變，playerId 在 required → 正常 markCompleted
            return true
        }

        return try await super.handleSubmission(playerId: playerId, submission: submission, context: context)
    }

    /// 處理上忍擊殺決策
    private func handleKillDecision(
        playerId: String,
        submission: GameSubmission,
        context: PhaseContext
    ) async throws {
        guard case .killDecision(let killData) = submission.data else { return }
        let syncService = context.syncService

        DomainLog.gameImportant("👑 Jonin kill decision from \(playerId): shouldKill=\(killData.shouldKill)")

        let playerName = context.allPlayers.first { $0.id == playerId }?.displayName ?? "Unknown"
        let targetName = context.allPlayers.first { $0.id == killData.targetId }?.displayName ?? "Unknown"

        // 清除提交
        try await syncService.clearSubmission(playerId)

        if killData.shouldKill {
            // 🔧 從 Firebase 讀取目標手牌（本地 players 陣列不同步其他玩家的手牌）
            let targetHand = try await syncService.getPlayerHandForHost(killData.targetId)
            let hasCounterCards = targetHand.contains { $0.type.isCounterCard }
            DomainLog.game("🛡️ [Jonin] Target \(killData.targetId) hand: \(targetHand.map { $0.type.rawValue }), hasCounterCards: \(hasCounterCards)")

            // 從 currentExecution 取得實際卡號
            let cardNumber = context.currentExecution?.cardNumber ?? 0

            // 設置 counterAttack 互動，等待被攻擊者確認/使用反制牌
            let interaction = PendingInteraction(
                type: .counterAttack,
                fromPlayerId: playerId,
                toPlayerId: killData.targetId,
                data: [
                    "attackerCardType": NinjaCardType.jonin.rawValue,
                    "attackerCardNumber": String(cardNumber),
                    "hasCounterCards": String(hasCounterCards),
                    "originalDecision": "kill"
                ]
            )

            let currentExecutionInfo = CurrentExecution(
                playerId: playerId,
                cardNumber: cardNumber,
                cardType: NinjaCardType.jonin.rawValue
            )

            // 廣播：上忍選擇擊殺（全體可見）
            let killAnnouncement = EffectAnnouncement(
                cardType: NinjaCardType.jonin.rawValue,
                actorId: playerId,
                actorName: playerName,
                targetId: killData.targetId,
                targetName: targetName,
                isKill: true
            )

            var state = SyncGameState.action(
                subPhase: .jonin, step: .execution, round: context.round,
                currentExecution: currentExecutionInfo, pendingInteraction: interaction
            )
            state.effectAnnouncement = killAnnouncement
            try await syncService.updateState(state)

            // 等待被攻擊者確認
            let progress = GameProgress.requiring(killData.targetId)
            try await syncService.updateProgress(progress)

            DomainLog.gameImportant("👑 [Jonin] Attack pending, hasCounterCards: \(hasCounterCards), waiting for \(killData.targetId)")

        } else {
            // 記錄放過 Log
            let declinedLog = GameLogEntry.joninSpared(
                actorId: playerId,
                actorName: playerName,
                targetId: killData.targetId,
                targetName: targetName
            )
            try await syncService.appendLog(declinedLog)

            DomainLog.gameImportant("✋ Jonin spared \(killData.targetId)")

            // 廣播：上忍選擇放過（全體可見）
            let spareAnnouncement = EffectAnnouncement(
                cardType: NinjaCardType.jonin.rawValue,
                actorId: playerId,
                actorName: playerName,
                targetId: killData.targetId,
                targetName: targetName,
                isSpare: true
            )

            var state = SyncGameState.action(
                subPhase: .jonin, step: .execution, round: context.round,
                currentExecution: nil, revealedInfo: nil
            )
            state.effectAnnouncement = spareAnnouncement
            try await syncService.updateState(state)
        }
    }
}
