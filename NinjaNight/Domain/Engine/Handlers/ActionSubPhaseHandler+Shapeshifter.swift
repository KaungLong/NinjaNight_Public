//
//  ActionSubPhaseHandler+Shapeshifter.swift
//  NinjaNight
//
//  百變者 Reaction 處理
//

import Foundation

nonisolated extension ActionSubPhaseHandler {

    // MARK: - Shapeshifter Reaction Handler

    /// 處理百變者確認反應（是否交換兩人流派牌）
    func handleShapeshifterConfirmReaction(
        playerId: String,
        reactionData: SubmissionData.ReactionData,
        pendingInteraction pending: PendingInteraction,
        context: PhaseContext
    ) async throws -> Bool {
        let shouldSwap = reactionData.data?["shouldSwap"] == "true"
        let target1Id = pending.data?["target1Id"] ?? ""
        let target2Id = pending.data?["target2Id"] ?? ""
        let target1Name = pending.data?["target1Name"] ?? "目標1"
        let target2Name = pending.data?["target2Name"] ?? "目標2"
        let actorName = playerName(playerId, context: context)

        DomainLog.gameImportant("🔄 [Shapeshifter] \(actorName) decided: swap=\(shouldSwap)")

        if shouldSwap {
            try await swapPlayerFactions(target1Id, target2Id, context: context)
            DomainLog.gameImportant("🔄 [Shapeshifter] Swapped factions: \(target1Name) ↔ \(target2Name)")
        }

        let logEntry = GameLogEntry.shapeshifterExecuted(
            actorId: playerId, actorName: actorName,
            target1Id: target1Id, target1Name: target1Name,
            target2Id: target2Id, target2Name: target2Name
        )
        try await context.syncService.appendLog(logEntry)
        try await context.syncService.clearSubmission(playerId)
        try await context.syncService.clearPendingInteraction()

        return true
    }

    // MARK: - Private Helpers

    private func swapPlayerFactions(
        _ player1Id: String, _ player2Id: String, context: PhaseContext
    ) async throws {
        let faction1 = try await context.syncService.getPlayerFaction(player1Id)
        let faction2 = try await context.syncService.getPlayerFaction(player2Id)
        try await context.syncService.updatePlayerFaction(player1Id, faction: faction2)
        try await context.syncService.updatePlayerFaction(player2Id, faction: faction1)

        // BUG-01 修復：若目標流派已公開，同步更新 publicPlayers
        let player1WasRevealed = context.allPlayers.first { $0.id == player1Id }?.factionCard != nil
        let player2WasRevealed = context.allPlayers.first { $0.id == player2Id }?.factionCard != nil
        if player1WasRevealed { _ = try await context.syncService.revealPlayerFaction(player1Id) }
        if player2WasRevealed { _ = try await context.syncService.revealPlayerFaction(player2Id) }
    }
}
