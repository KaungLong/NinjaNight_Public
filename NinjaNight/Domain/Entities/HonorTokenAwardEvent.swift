//
//  HonorTokenAwardEvent.swift
//  NinjaNight
//
//  榮譽標記獲取事件
//  描述玩家獲得榮譽標記的原因和詳情
//

import Foundation

// MARK: - AwardReason

/// 榮譽標記獲得原因
nonisolated enum AwardReason: String, Codable, Sendable {
    /// 回合獲勝
    case roundWinner = "roundWinner"
    
    /// 殉道者反制牌
    case martyrCounter = "martyrCounter"
    
    /// 顯示文字
    var displayText: String {
        switch self {
        case .roundWinner:
            return "回合獲勝"
        case .martyrCounter:
            return "殉道者犧牲"
        }
    }
    
    /// 表情符號
    var emoji: String {
        switch self {
        case .roundWinner:
            return GameEmoji.trophy
        case .martyrCounter:
            return GameEmoji.swords
        }
    }
}

// MARK: - HonorTokenAwardEvent

/// 榮譽標記獲取事件
nonisolated struct HonorTokenAwardEvent: Identifiable, Equatable, Sendable {
    let id: String
    let playerId: String
    let playerName: String
    let reason: AwardReason
    let token: HonorToken?     // 抽到的標記（可能為 nil 如果池子空了）
    let timestamp: Date
    
    init(
        id: String = UUID().uuidString,
        playerId: String,
        playerName: String,
        reason: AwardReason,
        token: HonorToken? = nil,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.playerId = playerId
        self.playerName = playerName
        self.reason = reason
        self.token = token
        self.timestamp = timestamp
    }
    
    /// 獲得的分數（池子空時為 0）
    var score: Int {
        token?.value.rawValue ?? 0
    }
    
    /// 顯示描述
    var displayDescription: String {
        if let token = token {
            return "\(playerName) \(reason.displayText)，獲得 \(token.value.rawValue) 分"
        } else {
            return "\(playerName) \(reason.displayText)"
        }
    }
}
