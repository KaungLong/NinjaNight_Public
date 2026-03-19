//
//  NinjaCardType.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - NinjaCardType

/// 忍者牌類型
nonisolated enum NinjaCardType: String, Codable, Sendable, CaseIterable {
    // MARK: - 主要牌（可主動使用，各 6 張）
    case spy           // 密探：查看流派牌
    case hermit        // 隱士：查看流派牌+忍者牌
    case trickster     // 騙徒：6種特殊效果
    case blindAssassin // 盲眼刺客：直接擊殺
    case jonin         // 上忍：查看後可擊殺

    // MARK: - 特殊牌
    case mastermind    // 首腦：被動牌，存活則陣營直接獲勝
    case martyr        // 殉道者：反制牌，被殺時獲得榮譽標記
    case reflector     // 還施僧：反制牌，被殺時反殺對方

    /// 顯示名稱
    var displayName: String {
        switch self {
        case .spy: return "密探"
        case .hermit: return "隱士"
        case .trickster: return "騙徒"
        case .blindAssassin: return "盲眼刺客"
        case .jonin: return "上忍"
        case .mastermind: return "首腦"
        case .martyr: return "殉道者"
        case .reflector: return "還施僧"
        }
    }

    /// 效果描述
    var effectDescription: String { defaultEffectDescription }

    /// 對應的行動子階段
    var actionSubPhase: ActionSubPhase? {
        switch self {
        case .spy: return .spy
        case .hermit: return .hermit
        case .trickster: return .trickster
        case .blindAssassin: return .blindAssassin
        case .jonin: return .jonin
        case .mastermind, .martyr, .reflector: return nil  // 特殊牌無對應階段
        }
    }

    /// 牌的分類
    var category: NinjaCardCategory {
        switch self {
        case .spy, .hermit, .trickster, .blindAssassin, .jonin:
            return .active
        case .mastermind:
            return .passive
        case .martyr, .reflector:
            return .counter
        }
    }

    /// 是否為主要牌（可主動使用）
    var isActiveCard: Bool {
        category == .active
    }

    /// 是否為被動牌
    var isPassiveCard: Bool {
        category == .passive
    }

    /// 是否為反制牌
    var isCounterCard: Bool {
        category == .counter
    }
    
    /// 是否為防禦牌 (Alias for isCounterCard)
    var isDefenseCard: Bool {
        isCounterCard
    }

    /// 圖示名稱
    var iconName: String {
        switch self {
        case .spy: return "eye.fill"
        case .hermit: return "house.lodge.fill"
        case .trickster: return "theatermasks.fill"
        case .blindAssassin: return "figure.fencing"
        case .jonin: return "crown.fill"
        case .mastermind: return "brain.head.profile"
        case .martyr: return "heart.fill"
        case .reflector: return "shield.lefthalf.filled"
        }
    }

    /// 主要牌列表（用於行動階段）
    static var activeCards: [NinjaCardType] {
        [.spy, .hermit, .trickster, .blindAssassin, .jonin]
    }

    /// 特殊牌列表
    static var specialCards: [NinjaCardType] {
        [.mastermind, .martyr, .reflector]
    }

    /// 預設卡牌效果說明（作為本地 fallback 與遠端設定 seed）
    static var defaultEffectDescriptionsByRawValue: [String: String] {
        var result: [String: String] = [:]
        for type in Self.allCases {
            result[type.rawValue] = type.defaultEffectDescription
        }
        return result
    }

    private var defaultEffectDescription: String {
        switch self {
        case .spy:
            return "查看一名玩家的流派牌"
        case .hermit:
            return "查看一名玩家的流派牌和一張忍者牌"
        case .trickster:
            return "發動特殊效果（依據牌面數字）"
        case .blindAssassin:
            return "擊殺一位玩家"
        case .jonin:
            return "查看一名玩家的流派牌，之後可選擇擊殺該玩家"
        case .mastermind:
            return "被動牌，無法主動打出。遊戲結束時若你存活且持有此牌，你的陣營直接獲勝"
        case .martyr:
            return "當被上忍或盲眼刺客擊殺時，可選擇打出此牌獲得一個榮譽標記（仍會死亡）"
        case .reflector:
            return "當被上忍或盲眼刺客擊殺時，可選擇打出此牌避免死亡並反殺對方"
        }
    }
}

// MARK: - NinjaCardCategory

/// 忍者牌分類
nonisolated enum NinjaCardCategory: String, Codable, Sendable {
    case active   // 主動牌：可在行動階段使用
    case passive  // 被動牌：無法主動使用（首腦）
    case counter  // 反制牌：特定時機觸發（殉道者、還施僧）
}
