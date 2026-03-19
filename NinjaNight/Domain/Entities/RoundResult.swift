//
//  RoundResult.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/2/2.
//

import Foundation

// MARK: - RoundWinner

/// 單局勝利者類型
nonisolated enum RoundWinner: String, Codable, Sendable {
    case lotus              // 🪷 蓮花派獲勝
    case crane              // 🦢 仙鶴派獲勝
    case tie                // ⚖️ 平手
    case roninMastermind    // 🥷 浪人持有首腦獲勝
    
    /// 顯示文字
    var displayText: String {
        switch self {
        case .lotus:
            return "\(GameEmoji.Faction.lotus) 蓮花派獲勝"
        case .crane:
            return "\(GameEmoji.Faction.crane) 仙鶴派獲勝"
        case .tie:
            return "\(GameEmoji.tie) 平手"
        case .roninMastermind:
            return "\(GameEmoji.Faction.ronin) 浪人（首腦）獲勝"
        }
    }
    
    /// 勝利emoji
    var emoji: String {
        switch self {
        case .lotus: return GameEmoji.Faction.lotus
        case .crane: return GameEmoji.Faction.crane
        case .tie: return GameEmoji.tie
        case .roninMastermind: return GameEmoji.Faction.ronin
        }
    }
}

// MARK: - RoundResult

/// 單局結算結果
nonisolated struct RoundResult: Codable, Sendable, Equatable {
    /// 勝利者類型
    let winner: RoundWinner
    
    /// 持有首腦的玩家 ID（如果有的話）
    let mastermindHolder: String?
    
    /// 蓮花派存活玩家
    let lotusAlivePlayers: [String]
    
    /// 仙鶴派存活玩家
    let craneAlivePlayers: [String]
    
    /// 浪人存活玩家
    let roninAlivePlayers: [String]
    
    /// 榮譽標記獲得者（玩家 ID 列表）
    let tokenRecipients: [String]
    
    // MARK: - Custom Decoding
    
    enum CodingKeys: String, CodingKey {
        case winner, mastermindHolder
        case lotusAlivePlayers, craneAlivePlayers, roninAlivePlayers
        case tokenRecipients
    }
    
    init(
        winner: RoundWinner,
        mastermindHolder: String? = nil,
        lotusAlivePlayers: [String] = [],
        craneAlivePlayers: [String] = [],
        roninAlivePlayers: [String] = [],
        tokenRecipients: [String] = []
    ) {
        self.winner = winner
        self.mastermindHolder = mastermindHolder
        self.lotusAlivePlayers = lotusAlivePlayers
        self.craneAlivePlayers = craneAlivePlayers
        self.roninAlivePlayers = roninAlivePlayers
        self.tokenRecipients = tokenRecipients
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        winner = try container.decode(RoundWinner.self, forKey: .winner)
        mastermindHolder = try container.decodeIfPresent(String.self, forKey: .mastermindHolder)
        // 提供預設空陣列以相容舊數據
        lotusAlivePlayers = try container.decodeIfPresent([String].self, forKey: .lotusAlivePlayers) ?? []
        craneAlivePlayers = try container.decodeIfPresent([String].self, forKey: .craneAlivePlayers) ?? []
        roninAlivePlayers = try container.decodeIfPresent([String].self, forKey: .roninAlivePlayers) ?? []
        tokenRecipients = try container.decodeIfPresent([String].self, forKey: .tokenRecipients) ?? []
    }
    
    // MARK: - Computed Properties
    
    /// 勝利顯示文字
    var winnerDisplayText: String {
        winner.displayText
    }
    
    /// 是否有首腦
    var hasMastermind: Bool {
        mastermindHolder != nil
    }
    
    /// 總存活人數
    var totalAlivePlayers: Int {
        lotusAlivePlayers.count + craneAlivePlayers.count + roninAlivePlayers.count
    }
    
    /// 榮譽標記獲得者數量
    var recipientCount: Int {
        tokenRecipients.count
    }
    
    /// 是否為首腦勝利
    var isMastermindVictory: Bool {
        mastermindHolder != nil
    }
    
    /// 勝利顯示文字（含首腦標記）
    var winnerDisplayTextWithMastermind: String {
        if isMastermindVictory {
            switch winner {
            case .lotus: return "\(GameEmoji.Faction.lotus) 蓮花派獲勝（首腦）"
            case .crane: return "\(GameEmoji.Faction.crane) 仙鶴派獲勝（首腦）"
            case .roninMastermind: return "\(GameEmoji.Faction.ronin) 浪人首腦勝利"
            case .tie: return winner.displayText
            }
        }
        return winner.displayText
    }
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension RoundResult {
    static func mock(
        winner: RoundWinner = .lotus,
        mastermindHolder: String? = nil,
        lotusAlive: [String] = ["player1", "player2"],
        craneAlive: [String] = ["player3"],
        roninAlive: [String] = [],
        recipients: [String] = ["player1", "player2"]
    ) -> RoundResult {
        RoundResult(
            winner: winner,
            mastermindHolder: mastermindHolder,
            lotusAlivePlayers: lotusAlive,
            craneAlivePlayers: craneAlive,
            roninAlivePlayers: roninAlive,
            tokenRecipients: recipients
        )
    }
}
#endif
