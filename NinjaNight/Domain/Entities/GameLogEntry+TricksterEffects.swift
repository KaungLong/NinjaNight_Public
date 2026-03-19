//
//  GameLogEntry+TricksterEffects.swift
//  NinjaNight
//
//  騙徒效果相關 Log factory methods
//

import Foundation

nonisolated extension GameLogEntry {

    // MARK: - Trickster Effect Logs

    /// 騙徒效果執行結果（公開 log）
    static func tricksterExecuted(
        actorId: String,
        actorName: String,
        targetIds: [String] = [],
        targetNames: [String] = [],
        effect: TricksterEffect,
        publicMessage: String,
        isHighlight: Bool = true
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardExecuted,
            actorId: actorId,
            actorName: actorName,
            targetIds: targetIds.isEmpty ? nil : targetIds,
            targetNames: targetNames.isEmpty ? nil : targetNames,
            cardType: .trickster,
            cardNumber: effect.rawValue,
            publicMessage: publicMessage,
            isHighlight: isHighlight
        )
    }

    /// 騙徒效果私人訊息（限定可見）
    static func tricksterPrivate(
        actorId: String,
        actorName: String,
        effect: TricksterEffect,
        publicMessage: String = "",
        privateMessage: String,
        visibleTo: Set<String>
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardExecuted,
            actorId: actorId,
            actorName: actorName,
            cardType: .trickster,
            cardNumber: effect.rawValue,
            publicMessage: publicMessage,
            privateMessage: privateMessage,
            visibleToPlayerIds: visibleTo,
            isHighlight: false
        )
    }

    /// 騙徒公開自己流派（裁判 / 竊賊）
    static func tricksterFactionRevealed(
        actorId: String,
        actorName: String,
        effect: TricksterEffect,
        factionText: String
    ) -> GameLogEntry {
        GameLogEntry(
            type: .factionRevealed,
            actorId: actorId,
            actorName: actorName,
            cardType: .trickster,
            cardNumber: effect.rawValue,
            publicMessage: "\(effect.emoji) \(actorName) 使用\(effect.displayName)公開了自己的流派：\(factionText)",
            isHighlight: true
        )
    }

    /// 騙徒查看他人流派（搗蛋鬼 / 百變者 / 靈魂商販 — 單一目標）
    static func tricksterFactionViewed(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        effect: TricksterEffect,
        privateResult: String? = nil
    ) -> GameLogEntry {
        GameLogEntry(
            type: .factionViewed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: .trickster,
            cardNumber: effect.rawValue,
            publicMessage: "\(effect.emoji) \(actorName) 使用\(effect.displayName)查看了 \(targetName) 的流派牌",
            privateMessage: privateResult.map { "\(targetName) 的流派牌是：\($0)" },
            visibleToPlayerIds: privateResult != nil ? [actorId] : [],
            isHighlight: privateResult != nil
        )
    }

    /// 騙徒查看兩人流派（百變者 — 雙目標）
    static func tricksterDualFactionViewed(
        actorId: String,
        actorName: String,
        target1Id: String,
        target1Name: String,
        target2Id: String,
        target2Name: String,
        effect: TricksterEffect,
        privateResult: String? = nil
    ) -> GameLogEntry {
        let publicMsg = "\(effect.emoji) \(actorName) 使用\(effect.displayName)查看了 \(target1Name) 和 \(target2Name) 的流派牌"
        return GameLogEntry(
            type: .factionViewed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [target1Id, target2Id],
            targetNames: [target1Name, target2Name],
            cardType: .trickster,
            cardNumber: effect.rawValue,
            publicMessage: publicMsg,
            privateMessage: privateResult,
            visibleToPlayerIds: privateResult != nil ? [actorId] : [],
            isHighlight: true
        )
    }

    /// 搗蛋鬼揭示選擇結果（揭示/不揭示）
    static func troublemakerRevealResult(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        revealed: Bool,
        factionText: String?
    ) -> GameLogEntry {
        GameLogEntry(
            type: revealed ? .factionRevealed : .cardExecuted,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: .trickster,
            cardNumber: TricksterEffect.troublemaker.rawValue,
            publicMessage: revealed
                ? "😈 \(actorName) 使用搗蛋鬼公開了 \(targetName) 的流派牌：\(factionText ?? "未知")"
                : "😈 \(actorName) 使用搗蛋鬼查看了 \(targetName) 的流派牌，選擇不公開",
            isHighlight: revealed
        )
    }

    /// 騙徒擊殺 log（裁判直接處決）
    static func tricksterKilled(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        effect: TricksterEffect,
        publicMessage: String
    ) -> GameLogEntry {
        GameLogEntry(
            type: .playerKilled,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: .trickster,
            cardNumber: effect.rawValue,
            publicMessage: publicMessage,
            isHighlight: true
        )
    }

    /// 靈魂商販查看結果（查看標記 / 僅查看）
    static func soulTraderViewed(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        viewType: String,
        suffix: String = "",
        privateMessage: String? = nil
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardExecuted,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: .trickster,
            cardNumber: TricksterEffect.soulTrader.rawValue,
            publicMessage: "👻 \(actorName) 使用靈魂商販查看了 \(targetName) 的\(viewType)\(suffix)",
            privateMessage: privateMessage,
            visibleToPlayerIds: privateMessage != nil ? [actorId] : [],
            isHighlight: false
        )
    }

    /// 靈魂商販交換標記 log
    static func soulTraderExchanged(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        privateMessage: String? = nil
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardExecuted,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: .trickster,
            cardNumber: TricksterEffect.soulTrader.rawValue,
            publicMessage: "👻 \(actorName) 用靈魂商販與 \(targetName) 交換了榮譽標記",
            privateMessage: privateMessage,
            visibleToPlayerIds: privateMessage != nil ? [actorId] : [],
            isHighlight: false
        )
    }

    /// 掘墓人拿取棄牌 log
    static func gravediggerRetrieved(
        actorId: String,
        actorName: String,
        card: NinjaCard,
        publicSuffix: String,
        privateSuffix: String,
        isHighlight: Bool
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardRetrieved,
            actorId: actorId,
            actorName: actorName,
            cardType: .trickster,
            cardNumber: TricksterEffect.gravedigger.rawValue,
            publicMessage: "⚰️ \(actorName) 使用掘墓人從棄牌堆\(publicSuffix)",
            privateMessage: "\(privateSuffix) \(card.type.displayName)#\(card.number)",
            visibleToPlayerIds: [actorId],
            isHighlight: isHighlight
        )
    }

    /// 百變者效果結果 log
    static func shapeshifterExecuted(
        actorId: String,
        actorName: String,
        target1Id: String,
        target1Name: String,
        target2Id: String,
        target2Name: String
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardExecuted,
            actorId: actorId,
            actorName: actorName,
            targetIds: [target1Id, target2Id],
            targetNames: [target1Name, target2Name],
            cardType: .trickster,
            cardNumber: TricksterEffect.shapeshifter.rawValue,
            publicMessage: "🔄 \(actorName) 對 \(target1Name) 和 \(target2Name) 使用了百變者",
            isHighlight: true
        )
    }
}
