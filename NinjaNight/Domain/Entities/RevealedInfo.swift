//
//  RevealedInfo.swift
//  NinjaNight
//
//  揭示資訊 / 效果廣播公告 / 當前執行卡牌
//

import Foundation

// MARK: - CurrentExecution

/// 當前執行的卡牌
nonisolated struct CurrentExecution: Codable, Sendable, Equatable {
    let playerId: String
    let cardNumber: Int
    let cardType: String
    let cardId: String?     // 牌 id（可選，舊資料相容）

    init(
        playerId: String,
        cardNumber: Int,
        cardType: String,
        cardId: String? = nil
    ) {
        self.playerId = playerId
        self.cardNumber = cardNumber
        self.cardType = cardType
        self.cardId = cardId
    }
}

// MARK: - RevealedInfo

/// 揭示的資訊（給執行者看的）
nonisolated struct RevealedInfo: Codable, Sendable, Equatable {
    let targetId: String
    let targetName: String
    let faction: FactionInfo?
    let cards: [CardInfo]?
    let honorTokens: [Int]?
    var awaitingKillDecision: Bool = false

    init(
        targetId: String,
        targetName: String,
        faction: FactionInfo? = nil,
        cards: [CardInfo]? = nil,
        honorTokens: [Int]? = nil,
        awaitingKillDecision: Bool = false
    ) {
        self.targetId = targetId
        self.targetName = targetName
        self.faction = faction
        self.cards = cards
        self.honorTokens = honorTokens
        self.awaitingKillDecision = awaitingKillDecision
    }

    struct FactionInfo: Codable, Sendable, Equatable {
        let type: String
        let number: Int

        var displayName: String {
            switch type {
            case "lotus": return "蓮花派 #\(number)"
            case "crane": return "仙鶴派 #\(number)"
            case "ronin": return "浪人"
            default: return "未知"
            }
        }
    }

    struct CardInfo: Codable, Sendable, Equatable {
        let type: String
        let number: Int
    }
}

// MARK: - EffectAnnouncement

/// 行動效果廣播公告
/// Host 在效果執行後寫入，所有客戶端顯示對應動畫
nonisolated struct EffectAnnouncement: Codable, Sendable, Equatable {
    let announcementId: String
    let cardType: String
    let actorId: String
    let actorName: String
    let targetId: String?
    let targetName: String?
    let isKill: Bool
    let isSpare: Bool
    let timestamp: TimeInterval

    init(
        cardType: String,
        actorId: String,
        actorName: String,
        targetId: String? = nil,
        targetName: String? = nil,
        isKill: Bool = false,
        isSpare: Bool = false
    ) {
        self.announcementId = UUID().uuidString
        self.cardType = cardType
        self.actorId = actorId
        self.actorName = actorName
        self.targetId = targetId
        self.targetName = targetName
        self.isKill = isKill
        self.isSpare = isSpare
        self.timestamp = Date().timeIntervalSince1970
    }
}
