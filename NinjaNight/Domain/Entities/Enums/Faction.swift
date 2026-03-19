//
//  Faction.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - Faction

/// 流派（陣營）
/// - lotus: 蓮花派
/// - crane: 仙鶴派
/// - ronin: 浪人（獨立陣營，奇數玩家時加入）
nonisolated enum Faction: String, Codable, Sendable, CaseIterable {
    case lotus  // 蓮花派
    case crane  // 仙鶴派
    case ronin  // 浪人
    
    /// 顯示名稱
    var displayName: String {
        switch self {
        case .lotus: return "蓮花派"
        case .crane: return "仙鶴派"
        case .ronin: return "浪人"
        }
    }
    
    /// Emoji 圖示
    var emoji: String {
        switch self {
        case .lotus: return GameEmoji.Faction.lotus
        case .crane: return GameEmoji.Faction.crane
        case .ronin: return GameEmoji.Faction.ronin
        }
    }
    
    /// 是否為獨立陣營
    var isIndependent: Bool {
        self == .ronin
    }
}
