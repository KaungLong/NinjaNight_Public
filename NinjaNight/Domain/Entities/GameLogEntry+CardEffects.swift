//
//  GameLogEntry+CardEffects.swift
//  NinjaNight
//
//  卡牌出牌 / 執行 / 攻擊相關 Log factory methods
//

import Foundation

nonisolated extension GameLogEntry {

    // MARK: - Card Logs

    /// 出牌 Log
    static func cardPlayed(
        actorId: String,
        actorName: String,
        card: NinjaCard
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardPlayed,
            actorId: actorId,
            actorName: actorName,
            cardType: card.type,
            cardNumber: card.number,
            message: "\(actorName) 打出了 \(card.displayText)",
            isHighlight: false
        )
    }

    /// 跳過出牌 Log
    static func cardSkipped(
        actorId: String,
        actorName: String,
        phaseName: String
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardSkipped,
            actorId: actorId,
            actorName: actorName,
            message: "\(actorName) 跳過了\(phaseName)",
            isHighlight: false
        )
    }

    // MARK: - Execution Logs

    /// 查看流派牌 Log（支援可見性控制）
    static func factionViewed(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        card: NinjaCard,
        revealedFaction: PlayerFaction? = nil
    ) -> GameLogEntry {
        let publicMsg = "\(actorName) 用\(card.displayText)查看了 \(targetName) 的流派牌"
        let privateMsg: String? = revealedFaction.map {
            "\(actorName) 用\(card.displayText)確認了 \(targetName) 的身份為\($0.displayName)"
        }
        return GameLogEntry(
            type: .factionViewed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: card.type,
            cardNumber: card.number,
            publicMessage: publicMsg,
            privateMessage: privateMsg,
            visibleToPlayerIds: [actorId],
            isHighlight: true
        )
    }

    /// 隱士查看（同時揭示流派牌和忍者牌）
    static func hermitViewed(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        card: NinjaCard,
        revealedFaction: PlayerFaction? = nil,
        revealedNinjaCard: NinjaCard? = nil
    ) -> GameLogEntry {
        let publicMsg = "\(actorName) 用\(card.displayText)查看了 \(targetName) 的流派牌和手牌"
        let privateMsg: String?
        if let faction = revealedFaction, let ninjaCard = revealedNinjaCard {
            privateMsg = "\(actorName) 用\(card.displayText)確認了 \(targetName) 為\(faction.displayName)，持有\(ninjaCard.displayText)"
        } else if let faction = revealedFaction {
            privateMsg = "\(actorName) 用\(card.displayText)確認了 \(targetName) 為\(faction.displayName)"
        } else {
            privateMsg = nil
        }
        return GameLogEntry(
            type: .factionViewed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: card.type,
            cardNumber: card.number,
            publicMessage: publicMsg,
            privateMessage: privateMsg,
            visibleToPlayerIds: [actorId],
            isHighlight: true
        )
    }

    /// 查看忍者牌 Log（通用）
    static func ninjaCardViewed(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        card: NinjaCard,
        revealedNinjaCard: NinjaCard? = nil
    ) -> GameLogEntry {
        let publicMsg = "\(actorName) 用\(card.displayText)查看了 \(targetName) 的忍者牌"
        let privateMsg: String? = revealedNinjaCard.map {
            "\(actorName) 用\(card.displayText)確認了 \(targetName) 持有\($0.displayText)"
        }
        return GameLogEntry(
            type: .ninjaCardViewed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: card.type,
            cardNumber: card.number,
            publicMessage: publicMsg,
            privateMessage: privateMsg,
            visibleToPlayerIds: [actorId],
            isHighlight: true
        )
    }

    /// 騙徒效果摘要 Log（舊路徑 fallback）
    static func tricksterPlaceholder(
        actorId: String,
        actorName: String,
        card: NinjaCard
    ) -> GameLogEntry {
        let effectName = card.tricksterEffect?.displayName ?? "騙徒"
        return GameLogEntry(
            type: .tricksterPlaceholder,
            actorId: actorId,
            actorName: actorName,
            cardType: card.type,
            cardNumber: card.number,
            publicMessage: "\(actorName) 使用了\(card.displayText)（\(effectName)）",
            isHighlight: true
        )
    }

    /// 發動攻擊 Log
    static func attackLaunched(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        card: NinjaCard
    ) -> GameLogEntry {
        GameLogEntry(
            type: .attackLaunched,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: card.type,
            cardNumber: card.number,
            message: "\(actorName) 用\(card.displayText)對 \(targetName) 發動攻擊",
            isHighlight: true
        )
    }

    /// 公開流派牌 Log
    static func factionRevealed(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        faction: Faction
    ) -> GameLogEntry {
        GameLogEntry(
            type: .factionRevealed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            message: "\(actorName) 公開了 \(targetName) 的身份：\(faction.displayName)",
            isHighlight: true
        )
    }

    /// 揭示自己流派牌 Log
    static func selfFactionRevealed(
        actorId: String,
        actorName: String,
        faction: Faction
    ) -> GameLogEntry {
        GameLogEntry(
            type: .factionRevealed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [actorId],
            targetNames: [actorName],
            message: "\(actorName) 揭示了自己的身份：\(faction.displayName)",
            isHighlight: true
        )
    }

    /// 玩家被殺 Log
    static func playerKilled(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String
    ) -> GameLogEntry {
        GameLogEntry(
            type: .playerKilled,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            message: "\(actorName) 擊殺了 \(targetName)",
            isHighlight: true
        )
    }

    /// 反制牌使用 Log（含反制類型：殉道者/還施僧）
    static func counterCardUsed(
        actorId: String,
        actorName: String,
        attackerId: String,
        attackerName: String,
        counterType: CounterType
    ) -> GameLogEntry {
        let message: String
        switch counterType {
        case .martyr:
            message = "\(actorName) 使用殉道者反制 \(attackerName) 的攻擊，獲得榮譽標記但仍死亡"
        case .reflector:
            message = "\(actorName) 使用還施僧反制 \(attackerName) 的攻擊，攻擊者反被擊殺"
        }
        return GameLogEntry(
            type: .counterUsed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [attackerId],
            targetNames: [attackerName],
            publicMessage: message,
            isHighlight: true
        )
    }

    /// 效果開始執行 Log（即時日誌）
    static func effectExecuting(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        card: NinjaCard
    ) -> GameLogEntry {
        GameLogEntry(
            type: .cardExecuting,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            cardType: card.type,
            cardNumber: card.number,
            message: "\(actorName) 正在對 \(targetName) 發動 \(card.displayText) 效果",
            isHighlight: false
        )
    }
}
