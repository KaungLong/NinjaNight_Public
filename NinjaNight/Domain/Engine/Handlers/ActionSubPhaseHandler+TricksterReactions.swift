//
//  ActionSubPhaseHandler+TricksterReactions.swift
//  NinjaNight
//
//  搗蛋鬼 / 靈魂商販 Reaction 處理
//

import Foundation

nonisolated extension ActionSubPhaseHandler {

    // MARK: - Troublemaker Confirm Reveal Handling

    /// 處理搗蛋鬼揭示選擇的 reaction
    func handleConfirmRevealReaction(
        playerId: String,
        reactionData: SubmissionData.ReactionData,
        pendingInteraction: PendingInteraction,
        context: PhaseContext
    ) async throws -> Bool {
        let shouldReveal = reactionData.accept
        let targetId = reactionData.data?["targetId"] ?? pendingInteraction.data?["targetId"] ?? ""
        let actorName = playerName(playerId, context: context)
        let targetName = playerName(targetId, context: context)

        var factionText: String?
        if shouldReveal {
            factionText = try await context.syncService.revealPlayerFaction(targetId)
            DomainLog.gameImportant("😈 [Troublemaker] \(actorName) revealed \(targetName)'s faction: \(factionText ?? "?")")
        } else {
            DomainLog.gameImportant("😈 [Troublemaker] \(actorName) chose to keep \(targetName)'s faction secret")
        }

        let logEntry = GameLogEntry.troublemakerRevealResult(
            actorId: playerId, actorName: actorName,
            targetId: targetId, targetName: targetName,
            revealed: shouldReveal, factionText: factionText
        )
        try await context.syncService.appendLog(logEntry)
        try await completeInteraction(playerId: playerId, context: context)
        DomainLog.gameImportant("✅ [Troublemaker] Reveal choice processed, advancing game")
        return true
    }

    // MARK: - Soul Trader Reaction Handlers

    /// 處理靈魂商販初始選擇（查看流派 or 查看標記）
    func handleSoulTraderChoiceReaction(
        playerId: String,
        reactionData: SubmissionData.ReactionData,
        pendingInteraction: PendingInteraction,
        context: PhaseContext
    ) async throws -> Bool {
        let viewFaction = reactionData.accept
        let targetId = reactionData.data?["targetId"] ?? pendingInteraction.data?["targetId"] ?? ""
        let targetName = pendingInteraction.data?["targetName"] ?? "目標"
        let actorName = playerName(playerId, context: context)

        DomainLog.gameImportant("👻 [SoulTrader] \(actorName) chose to view \(viewFaction ? "faction" : "tokens")")
        try await context.syncService.clearSubmission(playerId)

        if viewFaction {
            try await handleSoulTraderViewFactionChoice(
                playerId: playerId, targetId: targetId, targetName: targetName,
                actorName: actorName, context: context
            )
        } else {
            try await handleSoulTraderViewTokensChoice(
                playerId: playerId, targetId: targetId, targetName: targetName,
                actorName: actorName, context: context
            )
        }
        return false
    }

    /// 處理靈魂商販查看後的反應（確認或選擇標記）
    func handleSoulTraderViewReaction(
        playerId: String,
        reactionData: SubmissionData.ReactionData,
        pendingInteraction: PendingInteraction,
        context: PhaseContext
    ) async throws -> Bool {
        let action = reactionData.data?["action"]
        let canExchange = pendingInteraction.data?["canExchange"] == "true"
        let targetId = reactionData.data?["targetId"] ?? pendingInteraction.data?["targetId"] ?? ""
        let targetName = pendingInteraction.data?["targetName"] ?? "目標"

        if action == "confirm_only" || pendingInteraction.data?["canExchange"] == "false" {
            let isViewFaction = pendingInteraction.type == .soulTraderViewFaction
            let viewType = isViewFaction ? "流派牌" : "榮譽標記"
            return try await completeSoulTraderViewOnly(
                playerId: playerId, targetId: targetId, targetName: targetName,
                suffix: "（無法交換）", viewType: viewType, context: context
            )
        }

        if pendingInteraction.type == .soulTraderViewFaction,
           let myTokenId = reactionData.data?["myTokenId"],
           reactionData.data?["route"] == "A" {
            return try await handleSoulTraderRouteADirectExchange(
                playerId: playerId, myTokenId: myTokenId,
                targetId: targetId, targetName: targetName, context: context
            )
        }

        if pendingInteraction.type == .soulTraderViewFaction && !reactionData.accept && canExchange {
            return try await handleSoulTraderRouteASelectToken(
                playerId: playerId, targetId: targetId, targetName: targetName, context: context
            )
        }

        if let theirTokenId = reactionData.data?["theirTokenId"],
           let theirTokenValue = reactionData.data?["theirTokenValue"] {
            return try await handleSoulTraderRouteBSelectToken(
                playerId: playerId, targetId: targetId, targetName: targetName,
                theirTokenId: theirTokenId, theirTokenValue: theirTokenValue, context: context
            )
        }

        return false
    }

    /// 處理靈魂商販交換標記
    func handleSoulTraderExchangeReaction(
        playerId: String,
        reactionData: SubmissionData.ReactionData,
        pendingInteraction: PendingInteraction,
        context: PhaseContext
    ) async throws -> Bool {
        guard let myTokenId = reactionData.data?["myTokenId"],
              let targetId = reactionData.data?["targetId"] else {
            DomainLog.error("❌ [SoulTrader] Missing token data for exchange")
            return false
        }

        let route = reactionData.data?["route"] ?? pendingInteraction.data?["route"] ?? "A"
        let actorName = playerName(playerId, context: context)
        let targetName = pendingInteraction.data?["targetName"] ?? "目標"

        if route == "A" {
            DomainLog.gameImportant("👻 [SoulTrader] Route A: Random exchange, my token: \(myTokenId)")
            if let token = try await context.syncService.exchangeRandomToken(
                myPlayerId: playerId, myTokenId: myTokenId, theirPlayerId: targetId
            ) {
                try await appendSoulTraderExchangeLog(
                    playerId: playerId, actorName: actorName, targetId: targetId, targetName: targetName,
                    privateMessage: "你獲得了 \(token.value.rawValue) 分的標記", context: context
                )
            }
        } else {
            guard let theirTokenId = reactionData.data?["theirTokenId"]
                    ?? pendingInteraction.data?["selectedTheirTokenId"] else {
                DomainLog.error("❌ [SoulTrader] Missing their token ID for route B exchange")
                return false
            }
            DomainLog.gameImportant("👻 [SoulTrader] Route B: Specific exchange, my: \(myTokenId), their: \(theirTokenId)")
            try await context.syncService.exchangeSpecificTokens(
                myPlayerId: playerId, myTokenId: myTokenId,
                theirTokenId: theirTokenId, theirPlayerId: targetId
            )
            try await appendSoulTraderExchangeLog(
                playerId: playerId, actorName: actorName,
                targetId: targetId, targetName: targetName, context: context
            )
        }

        try await completeSoulTraderEffect(playerId: playerId, context: context)
        DomainLog.gameImportant("✅ [SoulTrader] Exchange completed, advancing game")
        return true
    }

    // MARK: - Soul Trader View Helpers

    private func handleSoulTraderViewFactionChoice(
        playerId: String, targetId: String, targetName: String,
        actorName: String, context: PhaseContext
    ) async throws {
        let factionInfo = try await context.syncService.getPlayerFactionInfo(targetId)

        let viewLog = GameLogEntry.tricksterFactionViewed(
            actorId: playerId, actorName: actorName,
            targetId: targetId, targetName: targetName,
            effect: .soulTrader, privateResult: factionInfo.displayText
        )
        try await context.syncService.appendLog(viewLog)

        let myTokens = try await context.syncService.getPlayerHonorTokens(playerId)
        let nextInteraction = PendingInteraction(
            type: .soulTraderViewFaction,
            fromPlayerId: playerId, toPlayerId: playerId,
            data: [
                "targetId": targetId, "targetName": targetName,
                "factionType": factionInfo.type.rawValue,
                "factionNumber": String(factionInfo.number),
                "factionDisplayText": factionInfo.displayText,
                "canExchange": myTokens.isEmpty ? "false" : "true"
            ]
        )
        try await context.syncService.setPendingInteraction(nextInteraction)
    }

    private func handleSoulTraderViewTokensChoice(
        playerId: String, targetId: String, targetName: String,
        actorName: String, context: PhaseContext
    ) async throws {
        let targetTokens = try await context.syncService.getPlayerHonorTokens(targetId)
        let tokenValues = targetTokens.map { String($0.value.rawValue) }.joined(separator: ", ")

        let viewLog = GameLogEntry.soulTraderViewed(
            actorId: playerId, actorName: actorName,
            targetId: targetId, targetName: targetName,
            viewType: "榮譽標記",
            privateMessage: "\(targetName) 的榮譽標記：\(tokenValues.isEmpty ? "無" : tokenValues) 分"
        )
        try await context.syncService.appendLog(viewLog)

        let nextInteraction = PendingInteraction(
            type: .soulTraderViewTokens,
            fromPlayerId: playerId, toPlayerId: playerId,
            data: ["targetId": targetId, "targetName": targetName]
        )
        try await context.syncService.setPendingInteraction(nextInteraction)
    }

    private func handleSoulTraderRouteADirectExchange(
        playerId: String, myTokenId: String,
        targetId: String, targetName: String, context: PhaseContext
    ) async throws -> Bool {
        DomainLog.gameImportant("👻 [SoulTrader] Route A: Direct token selection, executing random exchange")

        let exchangedToken = try await context.syncService.exchangeRandomToken(
            myPlayerId: playerId, myTokenId: myTokenId, theirPlayerId: targetId
        )

        let actorName = playerName(playerId, context: context)
        if let token = exchangedToken {
            try await appendSoulTraderExchangeLog(
                playerId: playerId, actorName: actorName, targetId: targetId, targetName: targetName,
                privateMessage: "交換獲得 \(token.value.rawValue) 分標記", context: context
            )
            DomainLog.gameImportant("👻 [SoulTrader] Route A exchange complete: got \(token.value.rawValue) points token")
        }

        try await completeSoulTraderEffect(playerId: playerId, context: context)
        return true
    }

    private func handleSoulTraderRouteASelectToken(
        playerId: String, targetId: String, targetName: String, context: PhaseContext
    ) async throws -> Bool {
        DomainLog.gameImportant("👻 [SoulTrader] Route A: View faction confirmed, proceeding to select own token")

        if try await handleNoTokensCase(playerId: playerId, targetId: targetId, targetName: targetName, viewType: "流派牌", context: context) {
            return true
        }

        let nextInteraction = PendingInteraction(
            type: .soulTraderSelectMyToken, fromPlayerId: playerId, toPlayerId: playerId,
            data: ["targetId": targetId, "targetName": targetName, "route": "A"]
        )
        try await context.syncService.setPendingInteraction(nextInteraction)
        try await context.syncService.clearSubmission(playerId)
        return false
    }

    private func handleSoulTraderRouteBSelectToken(
        playerId: String, targetId: String, targetName: String,
        theirTokenId: String, theirTokenValue: String, context: PhaseContext
    ) async throws -> Bool {
        DomainLog.gameImportant("👻 [SoulTrader] Selected their token: \(theirTokenId) (\(theirTokenValue) points)")

        if try await handleNoTokensCase(playerId: playerId, targetId: targetId, targetName: targetName, viewType: "榮譽標記", context: context) {
            return true
        }

        let nextInteraction = PendingInteraction(
            type: .soulTraderSelectMyToken, fromPlayerId: playerId, toPlayerId: playerId,
            data: [
                "targetId": targetId, "targetName": targetName,
                "selectedTheirTokenId": theirTokenId, "selectedTheirTokenValue": theirTokenValue,
                "route": "B"
            ]
        )
        try await context.syncService.setPendingInteraction(nextInteraction)
        try await context.syncService.clearSubmission(playerId)
        return false
    }

    private func handleNoTokensCase(
        playerId: String, targetId: String, targetName: String,
        viewType: String, context: PhaseContext
    ) async throws -> Bool {
        let myTokens = try await context.syncService.getPlayerHonorTokens(playerId)
        guard myTokens.isEmpty else { return false }

        DomainLog.gameImportant("👻 [SoulTrader] Player \(playerId) has no tokens to exchange, effect ends (view only)")
        return try await completeSoulTraderViewOnly(
            playerId: playerId, targetId: targetId, targetName: targetName,
            suffix: "（自身無標記可交換）", viewType: viewType, context: context
        )
    }

    private func completeSoulTraderViewOnly(
        playerId: String, targetId: String, targetName: String,
        suffix: String, viewType: String, context: PhaseContext
    ) async throws -> Bool {
        let actorName = playerName(playerId, context: context)
        let viewLog = GameLogEntry.soulTraderViewed(
            actorId: playerId, actorName: actorName,
            targetId: targetId, targetName: targetName,
            viewType: viewType, suffix: suffix
        )
        try await context.syncService.appendLog(viewLog)
        try await completeSoulTraderEffect(playerId: playerId, context: context)
        return true
    }

    private func completeSoulTraderEffect(playerId: String, context: PhaseContext) async throws {
        try await completeInteraction(playerId: playerId, context: context)
    }

    private func appendSoulTraderExchangeLog(
        playerId: String, actorName: String, targetId: String, targetName: String,
        privateMessage: String? = nil, context: PhaseContext
    ) async throws {
        let log = GameLogEntry.soulTraderExchanged(
            actorId: playerId, actorName: actorName,
            targetId: targetId, targetName: targetName,
            privateMessage: privateMessage
        )
        try await context.syncService.appendLog(log)
    }
}
