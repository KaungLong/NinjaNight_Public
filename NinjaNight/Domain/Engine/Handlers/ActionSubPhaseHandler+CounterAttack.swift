//
//  ActionSubPhaseHandler+CounterAttack.swift
//  NinjaNight
//
//  反制牌 Reaction 處理
//

import Foundation

nonisolated extension ActionSubPhaseHandler {

    // MARK: - Counter Attack Handling

    /// 處理反制牌（盲眼刺客/上忍被攻擊後的反應）
    func handleCounterAttackReaction(
        playerId: String,
        reactionData: SubmissionData.ReactionData,
        context: PhaseContext
    ) async throws -> Bool {
        guard let syncState = await context.syncService.currentState,
              let currentExecution = syncState.currentExecution else {
            DomainLog.error("❌ No current execution found for reaction")
            return false
        }

        let (logicState, action) = reconstructActionFromExecution(
            syncState: syncState, execution: currentExecution,
            targetPlayerId: playerId, context: context
        )

        let resolver = ReactionResolver()
        let result = resolver.finalize(action: action, gameState: logicState, reaction: reactionData)
        DomainLog.gameImportant("✅ Action finalized after reaction: \(result.description)")

        var newSyncState = syncState
        newSyncState.pendingInteraction = nil
        newSyncState.currentExecution = nil

        if let kill = result.killResult {
            newSyncState = try await applyKillWithCounterEffects(
                kill: kill,
                reactionData: reactionData,
                targetPlayerId: playerId,
                attackerId: currentExecution.playerId,
                state: newSyncState,
                context: context
            )
        }

        let attackerName = playerName(currentExecution.playerId, context: context)
        let targetDisplayName = playerName(playerId, context: context)
        let attackCardType = NinjaCardType(rawValue: currentExecution.cardType) ?? .blindAssassin
        let isKillResult = result.killResult?.success == true && result.killResult?.wasCountered == false
        newSyncState.effectAnnouncement = EffectAnnouncement(
            cardType: attackCardType.rawValue,
            actorId: currentExecution.playerId,
            actorName: attackerName,
            targetId: playerId,
            targetName: targetDisplayName,
            isKill: isKillResult
        )

        let logEntry = GameLogEntry.attackResult(
            actorId: action.playerId,
            actorName: playerName(action.playerId, context: context),
            targetId: playerId,
            targetName: playerName(playerId, context: context),
            description: result.description
        )
        try await context.syncService.appendLog(logEntry)

        try await context.syncService.updateState(newSyncState)
        try await context.syncService.clearSubmission(playerId)
        try await context.syncService.updateProgress(.alreadyCompleted(action.playerId))

        return true
    }

    // MARK: - Private Helpers

    private func reconstructActionFromExecution(
        syncState: SyncGameState, execution: CurrentExecution,
        targetPlayerId: String, context: PhaseContext
    ) -> (logicState: GameState, action: PlayerAction) {
        let logicState = GameState(
            phase: syncState.phase,
            subPhase: syncState.subPhase,
            round: syncState.round,
            players: context.allPlayers
        )
        let action = PlayerAction(
            playerId: execution.playerId,
            cardType: NinjaCardType(rawValue: execution.cardType) ?? .blindAssassin,
            targetId: targetPlayerId,
            subPhase: subPhase
        )
        return (logicState, action)
    }

    private func applyKillWithCounterEffects(
        kill: KillResult,
        reactionData: SubmissionData.ReactionData,
        targetPlayerId: String,
        attackerId: String,
        state: SyncGameState,
        context: PhaseContext
    ) async throws -> SyncGameState {
        var newState = state

        if kill.wasCountered {
            if let cardId = reactionData.data?["cardId"] {
                try await context.syncService.removeCardFromPlayerHand(targetPlayerId, cardId: cardId)
                DomainLog.gameImportant("🃏 [Counter] Removed counter card \(cardId) from \(targetPlayerId)")
            }

            if kill.counterType == .martyr {
                try await context.syncService.updatePlayerAlive(kill.targetId, isAlive: false)
                let awardedToken = try await context.syncService.giveHonorTokenToPlayer(kill.targetId)
                DomainLog.gameImportant("🙏 [Counter] Martyr used: \(targetPlayerId) died but gained honor token")

                if let token = awardedToken {
                    newState.martyrTokenAward = MartyrTokenAward(
                        playerId: kill.targetId,
                        playerName: playerName(kill.targetId, context: context),
                        token: token,
                        attackerId: attackerId,
                        attackerName: playerName(attackerId, context: context)
                    )
                    DomainLog.gameImportant("🎁 [Martyr] Token award set: +\(token.value.rawValue) points")
                }
            }

            if kill.counterType == .reflector && kill.attackerKilled {
                try await context.syncService.updatePlayerAlive(attackerId, isAlive: false)
                DomainLog.gameImportant("🪞 [Counter] Reflector used: attacker \(attackerId) killed")
            }
        } else if kill.success {
            try await context.syncService.updatePlayerAlive(kill.targetId, isAlive: false)
            DomainLog.gameImportant("💀 [Counter] Target \(kill.targetId) died (no counter)")
        }

        return newState
    }
}
