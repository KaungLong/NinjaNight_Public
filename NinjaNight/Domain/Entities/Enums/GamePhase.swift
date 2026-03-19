//
//  GamePhase.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - GamePhase

/// 遊戲階段
nonisolated enum GamePhase: String, Codable, Sendable {
    case waiting       // 等待玩家加入
    case dealing       // 發牌中
    case roundIntro    // 輪數顯示（7秒自動）
    case factionReveal // 流派確認階段
    case drafting      // 輪抽階段
    case action        // 行動階段
    case reveal        // 揭示階段
    case scoring       // 計分階段
    case finished      // 遊戲結束
    
    /// 顯示名稱
    var displayName: String {
        switch self {
        case .waiting: return "等待中"
        case .dealing: return "發牌中"
        case .roundIntro: return "輪數顯示"
        case .factionReveal: return "流派確認"
        case .drafting: return "輪抽階段"
        case .action: return "行動階段"
        case .reveal: return "揭示階段"
        case .scoring: return "計分階段"
        case .finished: return "遊戲結束"
        }
    }
    
    /// 階段說明
    var description: String {
        switch self {
        case .waiting:
            return "等待其他玩家加入房間"
        case .dealing:
            return "正在分配流派牌和忍者牌"
        case .roundIntro:
            return "準備開始新的一輪"
        case .factionReveal:
            return "確認你的流派身份"
        case .drafting:
            return "選擇要保留的忍者牌"
        case .action:
            return "依序執行忍者牌效果"
        case .reveal:
            return "揭示存活者的流派牌"
        case .scoring:
            return "計算本輪得分"
        case .finished:
            return "遊戲結束，結算最終分數"
        }
    }
}

// MARK: - ActionSubPhase

/// 行動子階段（對應五種忍者牌的結算順序）
nonisolated enum ActionSubPhase: Int, Codable, Sendable, CaseIterable {
    case spy = 1           // 1. 密探
    case hermit = 2        // 2. 隱士
    case trickster = 3     // 3. 騙徒
    case blindAssassin = 4 // 4. 盲眼刺客
    case jonin = 5         // 5. 上忍
    
    /// 顯示名稱
    var displayName: String {
        switch self {
        case .spy: return "密探階段"
        case .hermit: return "隱士階段"
        case .trickster: return "騙徒階段"
        case .blindAssassin: return "盲眼刺客階段"
        case .jonin: return "上忍階段"
        }
    }
    
    /// 對應的牌類型
    var cardType: NinjaCardType {
        switch self {
        case .spy: return .spy
        case .hermit: return .hermit
        case .trickster: return .trickster
        case .blindAssassin: return .blindAssassin
        case .jonin: return .jonin
        }
    }
    
    /// 簡短名稱（用於 UI pill 顯示）
    var shortName: String {
        switch self {
        case .spy: return "密探"
        case .hermit: return "隱士"
        case .trickster: return "騙徒"
        case .blindAssassin: return "刺客"
        case .jonin: return "上忍"
        }
    }
    
    /// 下一個子階段
    var next: ActionSubPhase? {
        ActionSubPhase(rawValue: self.rawValue + 1)
    }
    
    /// 階段說明（簡短）
    var description: String { defaultDescription }

    /// 階段詳細說明（用於 UI 顯示）
    var detailedDescription: String {
        switch self {
        case .spy:
            return "持有密探牌的玩家選擇目標，查看其流派牌"
        case .hermit:
            return "持有隱士牌的玩家選擇目標，查看其流派牌與一張忍者牌"
        case .trickster:
            return "持有騙徒牌的玩家發動特殊效果"
        case .blindAssassin:
            return "持有盲眼刺客牌的玩家選擇目標進行擊殺"
        case .jonin:
            return "持有上忍牌的玩家查看目標後可選擇擊殺"
        }
    }

    private var defaultDescription: String {
        switch self {
        case .spy: return "查看目標玩家的流派牌"
        case .hermit: return "查看目標玩家的流派牌與一張忍者牌"
        case .trickster: return "發動騙徒牌對應效果"
        case .blindAssassin: return "攻擊一名玩家"
        case .jonin: return "查看目標後可選擇擊殺"
        }
    }

    /// 階段圖示名稱
    var iconName: String {
        switch self {
        case .spy: return "eye.fill"
        case .hermit: return "house.lodge.fill"
        case .trickster: return "theatermasks.fill"
        case .blindAssassin: return "figure.fencing"
        case .jonin: return "crown.fill"
        }
    }
    
    /// 階段表情符號
    var emoji: String {
        switch self {
        case .spy: return "🔍"
        case .hermit: return "🧘"
        case .trickster: return "🎭"
        case .blindAssassin: return "🗡️"
        case .jonin: return "👑"
        }
    }
}

// MARK: - ActionStep

/// 行動階段步驟
nonisolated enum ActionStep: String, Codable, Sendable {
    case draft1         // 輪抽第一輪
    case draft2         // 輪抽第二輪
    case cardSelection  // 選牌階段：玩家選擇要出的牌
    case execution      // 執行階段：依編號順序執行卡牌效果
    
    var displayName: String {
        switch self {
        case .draft1: return "輪抽(1)"
        case .draft2: return "輪抽(2)"
        case .cardSelection: return "選牌"
        case .execution: return "執行"
        }
    }
}

// MARK: - RoomStatus

/// 房間狀態
nonisolated enum RoomStatus: String, Codable, Sendable {
    case waiting   // 等待玩家
    case playing   // 遊戲中
    case finished  // 已結束
}
