//
//  Player.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - Player

/// 房間內的玩家實體
/// 儲存在 Firestore /rooms/{roomId}/players/{playerId}
/// 遊戲中同步至 Realtime Database /games/{gameId}/players/{playerId}
nonisolated struct Player: Identifiable, Codable, Sendable, Equatable {
    let id: String
    let userId: String
    var displayName: String
    var isHost: Bool
    var isReady: Bool
    var factionCard: FactionCard?
    var hand: [NinjaCard]
    var isAlive: Bool
    var honorPoints: Int
    var status: PlayerStatus
    var lastSeen: Date  // 心跳時間戳
    
    // MARK: - Initialization
    
    init(
        id: String = UUID().uuidString,
        userId: String,
        displayName: String,
        isHost: Bool = false,
        isReady: Bool = false,
        factionCard: FactionCard? = nil,
        hand: [NinjaCard] = [],
        isAlive: Bool = true,
        honorPoints: Int = 0,
        status: PlayerStatus = .waiting,
        lastSeen: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.displayName = displayName
        self.isHost = isHost
        self.isReady = isReady
        self.factionCard = factionCard
        self.hand = hand
        self.isAlive = isAlive
        self.honorPoints = honorPoints
        self.status = status
        self.lastSeen = lastSeen
    }
}

// MARK: - PlayerStatus

/// 玩家在遊戲中的狀態
nonisolated enum PlayerStatus: String, Codable, Sendable {
    case waiting  // 等待行動
    case acted    // 已行動
    case dead     // 已死亡
}

// MARK: - ConnectionStatus

/// 玩家連線狀態
nonisolated enum ConnectionStatus: Sendable {
    case online       // 🟢 在線（15 秒內有心跳）
    case idle         // 🟡 閒置（15-30 秒）
    case offline      // 🔴 離線（超過 30 秒）
    
    init(lastSeen: Date) {
        let elapsed = Date().timeIntervalSince(lastSeen)
        switch elapsed {
        case ..<15:
            self = .online
        case 15..<30:
            self = .idle
        default:
            self = .offline
        }
    }
    
    var color: String {
        switch self {
        case .online: return "green"
        case .idle: return "yellow"
        case .offline: return "red"
        }
    }
}

// MARK: - Player Extensions

nonisolated extension Player {
    /// 連線狀態
    var connectionStatus: ConnectionStatus {
        ConnectionStatus(lastSeen: lastSeen)
    }
    
    /// 是否持有首腦牌
    var hasMastermind: Bool {
        hand.contains { $0.type == .mastermind }
    }
    
    /// 是否持有反制牌（殉道者或還施僧）
    var hasCounterCard: Bool {
        hand.contains { $0.type.isCounterCard }
    }

    /// 是否持有殉道者牌
    var hasMartyr: Bool {
        hand.contains { $0.type == .martyr }
    }

    /// 是否持有還施僧牌
    var hasReflector: Bool {
        hand.contains { $0.type == .reflector }
    }

    /// 取得反制牌
    var counterCards: [NinjaCard] {
        hand.filter { $0.type.isCounterCard }
    }
    
    /// 取得指定類型的牌
    func cards(ofType type: NinjaCardType) -> [NinjaCard] {
        hand.filter { $0.type == type }
    }
    
    /// 是否屬於指定陣營
    func belongsTo(faction: Faction) -> Bool {
        factionCard?.faction == faction
    }
    
    /// 流派牌數字
    var factionNumber: Int? {
        factionCard?.number
    }
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension Player {
    static func mock(
        id: String = UUID().uuidString,
        displayName: String = "TestPlayer",
        isHost: Bool = false,
        isReady: Bool = true,
        faction: Faction = .lotus,
        number: Int = 1,
        isAlive: Bool = true,
        hasMastermind: Bool = false
    ) -> Player {
        var hand: [NinjaCard] = [
            NinjaCard.mock(type: .spy),
            NinjaCard.mock(type: .blindAssassin)
        ]
        
        if hasMastermind {
            hand.append(NinjaCard.mock(type: .mastermind))
        }
        
        return Player(
            id: id,
            userId: "user_\(id)",
            displayName: displayName,
            isHost: isHost,
            isReady: isReady,
            factionCard: FactionCard(faction: faction, number: number),
            hand: hand,
            isAlive: isAlive,
            honorPoints: 0,
            status: isAlive ? .waiting : .dead
        )
    }
}
#endif
