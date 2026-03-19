//
//  ActionSubPhaseHandler+Gravedigger.swift
//  NinjaNight
//
//  掘墓人 Reaction 處理
//

import Foundation

nonisolated extension ActionSubPhaseHandler {

    // MARK: - Gravedigger Handlers

    /// 處理掘墓人卡牌選擇
    func handleGravediggerChoiceReaction(
        playerId: String,
        reactionData: SubmissionData.ReactionData,
        pendingInteraction: PendingInteraction,
        context: PhaseContext
    ) async throws -> Bool {
        guard let cardId = reactionData.data?["cardId"] else {
            DomainLog.error("❌ [Gravedigger] Missing cardId in reaction")
            return false
        }

        DomainLog.gameImportant("⚰️ [Gravedigger] Player \(playerId) selected card: \(cardId)")

        let interaction = PendingInteraction(
            type: .gravediggerAction,
            fromPlayerId: playerId,
            toPlayerId: playerId,
            data: [
                "selectedCardId": cardId,
                "cardType": reactionData.data?["cardType"] ?? "",
                "cardNumber": reactionData.data?["cardNumber"] ?? ""
            ]
        )

        try await context.syncService.setPendingInteraction(interaction)
        try await context.syncService.clearSubmission(playerId)
        return false
    }

    /// 處理掘墓人操作選擇（加入手牌 / 立即使用）
    func handleGravediggerActionReaction(
        playerId: String,
        reactionData: SubmissionData.ReactionData,
        pendingInteraction: PendingInteraction,
        context: PhaseContext
    ) async throws -> Bool {
        guard let action = reactionData.data?["action"],
              let cardIdString = pendingInteraction.data?["selectedCardId"],
              let cardId = UUID(uuidString: cardIdString) else {
            DomainLog.error("❌ [Gravedigger] Missing action or cardId")
            return false
        }

        let actorName = playerName(playerId, context: context)

        guard let card = try await context.syncService.removeFromDiscardPile(cardId: cardId) else {
            DomainLog.error("❌ [Gravedigger] Card \(cardId) not found in discard pile")
            return false
        }
        DomainLog.gameImportant("⚰️ [Gravedigger] Removed \(card.type.displayName)#\(card.number) from discard pile")

        if action == "addToHand" {
            try await context.syncService.addCardToPlayerHand(playerId, card: card)
            try await appendGravediggerLog(
                playerId: playerId, actorName: actorName, card: card,
                publicSuffix: "拿取了一張牌", privateSuffix: "拿取了", isHighlight: false, context: context
            )
            DomainLog.gameImportant("⚰️ [Gravedigger] Added \(card.type.displayName)#\(card.number) to \(playerId) hand")
            try await completeInteraction(playerId: playerId, context: context)
            return true

        } else if action == "useImmediately" {
            try await appendGravediggerLog(
                playerId: playerId, actorName: actorName, card: card,
                publicSuffix: "拿取並立即使用一張牌", privateSuffix: "立即使用", isHighlight: true, context: context
            )

            let executeInteraction = PendingInteraction(
                type: .gravediggerExecute,
                fromPlayerId: playerId,
                toPlayerId: await context.syncService.playerId,
                data: [
                    "cardId": card.id.uuidString,
                    "cardType": card.type.rawValue,
                    "cardNumber": String(card.number)
                ]
            )
            try await context.syncService.clearSubmission(playerId)
            try await context.syncService.setPendingInteraction(executeInteraction)
            DomainLog.gameImportant("⚰️ [Gravedigger] Set gravediggerExecute for \(card.type.displayName)#\(card.number)")
            return false
        }

        return false
    }

    // MARK: - Private Helpers

    private func appendGravediggerLog(
        playerId: String, actorName: String, card: NinjaCard,
        publicSuffix: String, privateSuffix: String,
        isHighlight: Bool, context: PhaseContext
    ) async throws {
        let logEntry = GameLogEntry.gravediggerRetrieved(
            actorId: playerId, actorName: actorName, card: card,
            publicSuffix: publicSuffix, privateSuffix: privateSuffix,
            isHighlight: isHighlight
        )
        try await context.syncService.appendLog(logEntry)
    }
}
