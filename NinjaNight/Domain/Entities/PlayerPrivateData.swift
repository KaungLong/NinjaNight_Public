//
//  PlayerPrivateData.swift
//  NinjaNight
//
//  玩家私有資料 + 陣營
//

import Foundation

// MARK: - PlayerPrivateData

nonisolated struct PlayerPrivateData: Codable, Sendable, Equatable {
    let playerId: String
    var hand: [NinjaCard]
    var faction: PlayerFaction

    init(playerId: String, hand: [NinjaCard] = [], faction: PlayerFaction) {
        self.playerId = playerId
        self.hand = hand
        self.faction = faction
    }
}

// MARK: - PlayerFaction

nonisolated struct PlayerFaction: Codable, Sendable, Equatable {
    let type: String
    let number: Int

    var faction: Faction {
        if let exactMatch = Faction(rawValue: type) { return exactMatch }
        let lowerType = type.lowercased()
        if let match = Faction(rawValue: lowerType) { return match }
        return .lotus
    }

    var displayName: String {
        switch faction {
        case .lotus: return "蓮花派 #\(number)"
        case .crane: return "仙鶴派 #\(number)"
        case .ronin: return "浪人"
        }
    }

    var factionEmoji: String {
        switch faction {
        case .lotus: return GameEmoji.Faction.lotus
        case .crane: return GameEmoji.Faction.crane
        case .ronin: return GameEmoji.Faction.ronin
        }
    }
}
