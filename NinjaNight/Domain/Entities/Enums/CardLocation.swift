//
//  CardLocation.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/30.
//

import Foundation

// MARK: - CardLocation

/// 卡牌位置狀態
/// 追蹤卡牌在遊戲中的位置，用於生命週期管理
nonisolated enum CardLocation: String, Codable, Sendable, CaseIterable {
    /// 牌庫（未發出）
    case deck
    
    /// 手牌（玩家持有）
    case hand
    
    /// 待執行（已選出但未結算）
    case pending
    
    /// 棄牌堆（已使用或棄掉）
    case discard
    
    /// 顯示名稱
    var displayName: String {
        switch self {
        case .deck: return "牌庫"
        case .hand: return "手牌"
        case .pending: return "待執行"
        case .discard: return "棄牌堆"
        }
    }
}
