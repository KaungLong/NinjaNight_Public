//
//  TricksterExecutor.swift
//  NinjaNight
//
//  負責執行騙徒牌的具體效果
//

import Foundation

/// 負責執行騙徒牌效果
nonisolated enum TricksterExecutor {
    
    /// 執行騙徒效果
    static func execute(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        secondTargetId: String? = nil,
        context: PhaseContext
    ) async throws -> ActionResult {
        let effectName = card.tricksterEffect?.displayName ?? "騙徒"
        DomainLog.gameImportant("🎭 [Executor] Trickster #\(card.number) (\(effectName)) by \(playerId)")
        
        // 建構初始效果結果
        guard let result = buildTricksterResult(
            card: card, playerId: playerId, targetId: targetId,
            players: context.allPlayers
        ) else {
            return ActionResult(success: false, description: "Game state not found")
        }
        
        // 執行效果的 Firebase 更新
        guard let effect = TricksterEffect(rawValue: card.number) else {
            return result
        }
        
        switch effect {
        case .judge:
            return try await executeJudgeEffect(
                playerId: playerId,
                targetId: targetId,
                context: context,
                resolvedResult: result
            )
            
        case .troublemaker:
            return try await executeTroublemakerEffect(playerId: playerId, targetId: targetId, context: context)
            
        case .thief:
            try await executeThiefEffect(playerId: playerId, targetId: targetId, context: context)
            
        case .soulTrader:
            return try await executeSoulTraderEffect(playerId: playerId, targetId: targetId, context: context)

        case .shapeshifter:
            return try await executeShapeshifterEffect(
                playerId: playerId,
                targetId: targetId,
                secondTargetId: secondTargetId ?? "",
                context: context
            )
            
        case .gravedigger:
            return try await executeGravediggerEffect(playerId: playerId, context: context)
        }
        
        return result
    }
    
    // MARK: - Effect Result Building

    /// 根據騙徒牌編號與場上玩家建構初始 ActionResult（純同步，無 Firebase 依賴）
    static func buildTricksterResult(
        card: NinjaCard, playerId: String, targetId: String, players: [Player]
    ) -> ActionResult? {
        guard let actor = players.first(where: { $0.id == playerId }) else { return nil }
        guard let effect = TricksterEffect(rawValue: card.number) else { return nil }

        var result = ActionResult(
            success: true,
            description: "\(actor.displayName) 發動騙徒效果：\(effect.displayName)"
        )
        result.tricksterEffect = effect

        switch effect {
        case .shapeshifter:
            result.description = "百變者效果：可查看並交換兩位玩家的流派牌"
        case .gravedigger:
            result.description = "掘墓人效果：可從棄牌堆拿取一張忍者牌"
        case .troublemaker:
            if let target = players.first(where: { $0.id == targetId }) {
                result.revealedInfo = ActionRevealedInfo(targetId: targetId, factionCard: target.factionCard)
                result.description = "搗蛋鬼：查看了 \(target.displayName) 的流派牌"
            }
        case .soulTrader:
            if let target = players.first(where: { $0.id == targetId }) {
                result.revealedInfo = ActionRevealedInfo(targetId: targetId, factionCard: target.factionCard)
                result.description = "靈魂商販：查看了 \(target.displayName) 的資訊，可交換榮譽標記"
            }
        case .thief:
            result.revealedInfo = ActionRevealedInfo(targetId: actor.id, factionCard: actor.factionCard)
            result.description = "竊賊：\(actor.displayName) 揭示流派牌，可偷取榮譽標記"
        case .judge:
            result.revealedInfo = ActionRevealedInfo(targetId: actor.id, factionCard: actor.factionCard)
            if let target = players.first(where: { $0.id == targetId }) {
                result.killResult = KillResult(targetId: targetId, success: true, wasCountered: false)
                result.description = "裁判：\(actor.displayName) 揭示流派牌，擊殺了 \(target.displayName)（無視反制）"
            }
        }

        DomainLog.game("Trickster #\(card.number) (\(effect.displayName)) executed by \(actor.displayName)")
        return result
    }

    // MARK: - Individual Effect Implementations

    private static func executeJudgeEffect(
        playerId: String,
        targetId: String,
        context: PhaseContext,
        resolvedResult: ActionResult
    ) async throws -> ActionResult {
        guard !targetId.isEmpty else {
            DomainLog.error("❌ [Judge] No target specified")
            return ActionResult(success: false, description: "未選擇目標")
        }
        
        let attacker = context.allPlayers.first { $0.id == playerId }
        let attackerName = attacker?.displayName ?? "裁判"
        let target = context.allPlayers.first { $0.id == targetId }
        let targetName = target?.displayName ?? "目標"

        let actorFaction = try await context.syncService.getPlayerFaction(playerId)
        let factionCard = FactionCard(
            faction: actorFaction.faction,
            number: actorFaction.number
        )
        let factionText = try await context.syncService.revealPlayerFaction(playerId) ?? actorFaction.displayName
        DomainLog.gameImportant("⚖️ [Judge] \(attackerName) revealed their faction: \(factionText)")
        
        try await context.syncService.updatePlayerAlive(targetId, isAlive: false)
        DomainLog.gameImportant("⚖️ [Judge] \(attackerName) killed \(targetName) (bypass counter cards)")
        
        let revealLog = GameLogEntry.tricksterFactionRevealed(
            actorId: playerId,
            actorName: attackerName,
            effect: .judge,
            factionText: factionText
        )
        try await context.syncService.appendLog(revealLog)
        
        let killLog = GameLogEntry.tricksterKilled(
            actorId: playerId,
            actorName: attackerName,
            targetId: targetId,
            targetName: targetName,
            effect: .judge,
            publicMessage: "⚖️ \(attackerName) 直接處決了 \(targetName)（裁判無視反制牌）"
        )
        try await context.syncService.appendLog(killLog)
        
        var finalResult = resolvedResult
        finalResult.revealedInfo = ActionRevealedInfo(
            targetId: playerId,
            factionCard: factionCard
        )
        finalResult.killResult = KillResult(
            targetId: targetId,
            success: true,
            wasCountered: false
        )
        finalResult.description = "裁判：\(attackerName) 揭示流派牌，擊殺了 \(targetName)（無視反制）"
        finalResult.tricksterEffect = .judge
        return finalResult
    }
    
    private static func executeTroublemakerEffect(
        playerId: String,
        targetId: String,
        context: PhaseContext
    ) async throws -> ActionResult {
        guard !targetId.isEmpty else {
            DomainLog.error("❌ [Troublemaker] No target specified")
            return ActionResult(success: false, description: "未選擇目標")
        }
        
        let actor = context.allPlayers.first { $0.id == playerId }
        let actorName = actor?.displayName ?? "搗蛋鬼"
        let target = context.allPlayers.first { $0.id == targetId }
        let targetName = target?.displayName ?? "目標"
        
        let factionInfo = try await context.syncService.getPlayerFactionInfo(targetId)
        let factionCard = FactionCard(faction: factionInfo.type, number: factionInfo.number)
        
        DomainLog.gameImportant("😈 [Troublemaker] \(actorName) viewed \(targetName)'s faction: \(factionInfo.displayText)")
        
        let viewLog = GameLogEntry.tricksterFactionViewed(
            actorId: playerId,
            actorName: actorName,
            targetId: targetId,
            targetName: targetName,
            effect: .troublemaker,
            privateResult: factionInfo.displayText
        )
        try await context.syncService.appendLog(viewLog)
        
        let interaction = PendingInteraction(
            type: .confirmReveal,
            fromPlayerId: playerId,
            toPlayerId: playerId,
            data: [
                "targetId": targetId,
                "targetName": targetName,
                "factionType": factionInfo.type.rawValue,
                "factionNumber": String(factionInfo.number),
                "factionDisplayText": factionInfo.displayText
            ]
        )
        
        return ActionResult(
            success: true,
            description: "搗蛋鬼：\(actorName) 查看了 \(targetName) 的流派牌：\(factionInfo.displayText)",
            revealedInfo: ActionRevealedInfo(targetId: targetId, factionCard: factionCard),
            killResult: nil,
            tricksterEffect: .troublemaker,
            pendingInteraction: interaction
        )
    }
    
    private static func executeThiefEffect(
        playerId: String,
        targetId: String,
        context: PhaseContext
    ) async throws {
        let thief = context.allPlayers.first { $0.id == playerId }
        let thiefName = thief?.displayName ?? "竊賊"
        
        let factionText = try await context.syncService.revealPlayerFaction(playerId)
        DomainLog.gameImportant("🥷 [Thief] \(thiefName) revealed own faction: \(factionText ?? "?")")
        
        let revealLog = GameLogEntry.tricksterFactionRevealed(
            actorId: playerId,
            actorName: thiefName,
            effect: .thief,
            factionText: factionText ?? "未知"
        )
        try await context.syncService.appendLog(revealLog)
        
        if targetId.isEmpty {
            DomainLog.warning("⚠️ [Thief] No valid target - no player has more tokens")
            let noTargetLog = GameLogEntry.tricksterExecuted(
                actorId: playerId,
                actorName: thiefName,
                effect: .thief,
                publicMessage: "🥷 \(thiefName) 發動竊賊效果，但場上沒有榮譽標記比自己多的玩家",
                isHighlight: false
            )
            try await context.syncService.appendLog(noTargetLog)
            return
        }
        
        let target = context.allPlayers.first { $0.id == targetId }
        let targetName = target?.displayName ?? "目標"
        
        let stolenToken = try await context.syncService.transferHonorToken(from: targetId, to: playerId)
        
        try await logThiefStealResult(
            stolenToken: stolenToken, thiefId: playerId, thiefName: thiefName,
            targetId: targetId, targetName: targetName, context: context
        )
    }
    
    /// 記錄竊賊偷取結果（成功：公開 + 雙方私訊；失敗：公開提示）
    private static func logThiefStealResult(
        stolenToken: HonorToken?, thiefId: String, thiefName: String,
        targetId: String, targetName: String, context: PhaseContext
    ) async throws {
        if let token = stolenToken {
            let tokenValue = token.value.rawValue
            DomainLog.gameImportant("🥷 [Thief] \(thiefName) stole \(tokenValue)分 token from \(targetName)")

            let stealLog = GameLogEntry.tricksterExecuted(
                actorId: thiefId,
                actorName: thiefName,
                targetIds: [targetId],
                targetNames: [targetName],
                effect: .thief,
                publicMessage: "🥷 \(thiefName) 從 \(targetName) 處偷取了一個榮譽標記"
            )
            try await context.syncService.appendLog(stealLog)

            let thiefPrivateLog = GameLogEntry.tricksterPrivate(
                actorId: thiefId,
                actorName: thiefName,
                effect: .thief,
                privateMessage: "🎉 你偷取了 \(targetName) 的 \(tokenValue)分 榮譽標記！",
                visibleTo: [thiefId]
            )
            try await context.syncService.appendLog(thiefPrivateLog)

            let victimPrivateLog = GameLogEntry.tricksterPrivate(
                actorId: thiefId,
                actorName: thiefName,
                effect: .thief,
                privateMessage: "😱 你的 \(tokenValue)分 榮譽標記被 \(thiefName) 偷走了！",
                visibleTo: [targetId]
            )
            try await context.syncService.appendLog(victimPrivateLog)

        } else {
            DomainLog.warning("⚠️ [Thief] \(targetName) has no tokens to steal")
            let failLog = GameLogEntry.tricksterExecuted(
                actorId: thiefId,
                actorName: thiefName,
                targetIds: [targetId],
                targetNames: [targetName],
                effect: .thief,
                publicMessage: "🥷 \(thiefName) 嘗試偷取 \(targetName) 的榮譽標記，但對方沒有標記",
                isHighlight: false
            )
            try await context.syncService.appendLog(failLog)
        }
    }

    private static func executeSoulTraderEffect(
        playerId: String,
        targetId: String,
        context: PhaseContext
    ) async throws -> ActionResult {
        guard !targetId.isEmpty else {
            DomainLog.error("❌ [SoulTrader] No target specified")
            return ActionResult(success: false, description: "未選擇目標")
        }
        
        let actor = context.allPlayers.first { $0.id == playerId }
        let actorName = actor?.displayName ?? "靈魂商販"
        let target = context.allPlayers.first { $0.id == targetId }
        let targetName = target?.displayName ?? "目標"
        
        let targetTokens = try await context.syncService.getPlayerHonorTokens(targetId)
        let targetHasTokens = !targetTokens.isEmpty
        
        DomainLog.gameImportant("👻 [SoulTrader] \(actorName) targeting \(targetName), target has \(targetTokens.count) tokens")
        
        let actionLog = GameLogEntry.tricksterExecuted(
            actorId: playerId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            effect: .soulTrader,
            publicMessage: "👻 \(actorName) 對 \(targetName) 使用了靈魂商販"
        )
        try await context.syncService.appendLog(actionLog)
        
        if targetHasTokens {
            let interaction = PendingInteraction(
                type: .soulTraderChoice,
                fromPlayerId: playerId,
                toPlayerId: playerId,
                data: [
                    "targetId": targetId,
                    "targetName": targetName,
                    "targetHasTokens": "true"
                ]
            )
            
            return ActionResult(
                success: true,
                description: "靈魂商販：選擇查看 \(targetName) 的流派或標記",
                revealedInfo: nil,
                killResult: nil,
                tricksterEffect: .soulTrader,
                pendingInteraction: interaction
            )
        } else {
            // 目標無標記，仍顯示選擇畫面但只有「查看流派」可選
            let interaction = PendingInteraction(
                type: .soulTraderChoice,
                fromPlayerId: playerId,
                toPlayerId: playerId,
                data: [
                    "targetId": targetId,
                    "targetName": targetName,
                    "targetHasTokens": "false"
                ]
            )

            return ActionResult(
                success: true,
                description: "靈魂商販：選擇查看 \(targetName) 的流派（對方無標記）",
                revealedInfo: nil,
                killResult: nil,
                tricksterEffect: .soulTrader,
                pendingInteraction: interaction
            )
        }
    }
    
    private static func executeGravediggerEffect(
        playerId: String,
        context: PhaseContext
    ) async throws -> ActionResult {
        let actorName = context.allPlayers.first { $0.id == playerId }?.displayName ?? "掘墓人"
        
        let discardPile = try await context.syncService.getDiscardPile()
        DomainLog.gameImportant("⚰️ [Gravedigger] \(actorName) checking discard pile: \(discardPile.count) cards")
        
        // 過濾掉掘墓人牌本身，防止遞迴掘墓人
        let filteredPile = discardPile.filter { !($0.type == .trickster && $0.number == 2) }

        if filteredPile.isEmpty {
            let logEntry = GameLogEntry.tricksterExecuted(
                actorId: playerId,
                actorName: actorName,
                effect: .gravedigger,
                publicMessage: "⚰️ \(actorName) 使用掘墓人但棄牌堆無可用的牌",
                isHighlight: false
            )
            try await context.syncService.appendLog(logEntry)

            return ActionResult(
                success: false,
                description: "掘墓人：棄牌堆無可用的牌，效果無效",
                tricksterEffect: .gravedigger
            )
        }
        let shuffled = filteredPile.shuffled()
        let selectedCards = Array(shuffled.prefix(2))
        
        DomainLog.gameImportant("⚰️ [Gravedigger] Selected \(selectedCards.count) cards: \(selectedCards.map { "\($0.type.displayName)#\($0.number)" }.joined(separator: ", "))")
        
        var cardsData: [[String: String]] = []
        for card in selectedCards {
            cardsData.append([
                "id": card.id.uuidString,
                "type": card.type.rawValue,
                "number": String(card.number)
            ])
        }
        
        let interaction = PendingInteraction(
            type: .gravediggerChoice,
            fromPlayerId: playerId,
            toPlayerId: playerId,
            data: [
                "cards": cardsData.map { dict in dict.map { "\($0.key):\($0.value)" }.joined(separator: "|") }.joined(separator: ";;")
            ]
        )
        
        try await context.syncService.setPendingInteraction(interaction)
        
        let logEntry = GameLogEntry.tricksterExecuted(
            actorId: playerId,
            actorName: actorName,
            effect: .gravedigger,
            publicMessage: "⚰️ \(actorName) 使用掘墓人查看棄牌堆",
            isHighlight: false
        )
        try await context.syncService.appendLog(logEntry)
        
        return ActionResult(
            success: true,
            description: "掘墓人：選擇 \(selectedCards.count) 張牌",
            tricksterEffect: .gravedigger,
            pendingInteraction: interaction
        )
    }
    
    private static func executeShapeshifterEffect(
        playerId: String,
        targetId: String,
        secondTargetId: String,
        context: PhaseContext
    ) async throws -> ActionResult {
        let actor = context.allPlayers.first { $0.id == playerId }
        let actorName = actor?.displayName ?? "百變者"
        let target1 = context.allPlayers.first { $0.id == targetId }
        let target1Name = target1?.displayName ?? "目標1"
        let target2 = context.allPlayers.first { $0.id == secondTargetId }
        let target2Name = target2?.displayName ?? "目標2"
        
        guard !targetId.isEmpty, !secondTargetId.isEmpty else {
            DomainLog.error("❌ [Shapeshifter] Missing target(s)")
            return ActionResult(success: false, description: "百變者：缺少目標")
        }
        
        let faction1Info = try await context.syncService.getPlayerFactionInfo(targetId)
        let faction2Info = try await context.syncService.getPlayerFactionInfo(secondTargetId)
        
        DomainLog.gameImportant("🔄 [Shapeshifter] \(actorName) viewing factions: \(target1Name)=\(faction1Info.displayText), \(target2Name)=\(faction2Info.displayText)")
        
        try await context.syncService.markAsShapeshifterTarget(targetId)
        try await context.syncService.markAsShapeshifterTarget(secondTargetId)
        
        let logEntry = GameLogEntry.tricksterExecuted(
            actorId: playerId,
            actorName: actorName,
            targetIds: [targetId, secondTargetId],
            targetNames: [target1Name, target2Name],
            effect: .shapeshifter,
            publicMessage: "🔄 \(actorName) 使用百變者查看了 \(target1Name) 和 \(target2Name) 的流派牌"
        )
        try await context.syncService.appendLog(logEntry)
        
        let privateLog = GameLogEntry.tricksterDualFactionViewed(
            actorId: playerId,
            actorName: actorName,
            target1Id: targetId,
            target1Name: target1Name,
            target2Id: secondTargetId,
            target2Name: target2Name,
            effect: .shapeshifter,
            privateResult: "\(target1Name): \(faction1Info.displayText)、\(target2Name): \(faction2Info.displayText)"
        )
        try await context.syncService.appendLog(privateLog)
        
        let interaction = PendingInteraction(
            type: .shapeshifterConfirm,
            fromPlayerId: playerId,
            toPlayerId: playerId,
            data: [
                "target1Id": targetId,
                "target1Name": target1Name,
                "target1Faction": faction1Info.type.rawValue,
                "target1Number": String(faction1Info.number),
                "target1DisplayText": faction1Info.displayText,
                "target2Id": secondTargetId,
                "target2Name": target2Name,
                "target2Faction": faction2Info.type.rawValue,
                "target2Number": String(faction2Info.number),
                "target2DisplayText": faction2Info.displayText
            ]
        )
        
        return ActionResult(
            success: true,
            description: "百變者：\(actorName) 查看了 \(target1Name) 和 \(target2Name) 的流派牌",
            tricksterEffect: .shapeshifter,
            pendingInteraction: interaction
        )
    }
}
