//
//  ActionPhaseZone.swift
//  NinjaNight
//
//  行動階段子區域狀態定義
//

import SwiftUI

// MARK: - ActionPhase 佈局規格

/// ActionPhaseView 的佈局比例常數
/// 所有區域比例總和必須為 1.0 (100%)
enum ActionPhaseLayoutMetrics {
    /// 遊戲桌區域高度比例
    static let gameTableRatio: CGFloat = 0.35
    /// 子階段標題高度比例（含 ExecutionQueueView）
    static let headerRatio: CGFloat = 0.12
    /// 行動內容區高度比例
    static let actionContentRatio: CGFloat = 0.20
    /// 底部區域（手牌+按鈕）高度比例
    static let bottomAreaRatio: CGFloat = 0.26
    /// 等待狀態列高度比例
    static let waitingStatusRatio: CGFloat = 0.07
    
    /// 手牌區寬度比例（底部左側）
    static let handCardsWidthRatio: CGFloat = 0.65
    /// 按鈕區寬度比例（底部右側）
    static let buttonsWidthRatio: CGFloat = 0.35
    
    // 驗證總和為 1.0
    static var isValidVerticalLayout: Bool {
        let total = gameTableRatio + headerRatio + actionContentRatio + bottomAreaRatio + waitingStatusRatio
        return abs(total - 1.0) < 0.001
    }
    
    static var isValidHorizontalLayout: Bool {
        let total = handCardsWidthRatio + buttonsWidthRatio
        return abs(total - 1.0) < 0.001
    }
}

/// 卡牌尺寸規格
/// 確保所有卡牌相關 View 使用一致的尺寸
enum CardDimensions {
    static let width: CGFloat = 70
    static let height: CGFloat = 95
    static var aspectRatio: CGFloat { width / height }
}

// MARK: - ActionPhase Zone States

/// 遊戲桌區域狀態
enum GameTableState: Equatable {
    /// 正常顯示
    case normal
    /// 選擇目標中
    case selectingTarget(validTargets: [String])
    /// 顯示行動結果
    case showingResult(targetId: String)
}

/// 行動區域狀態
enum ActionZoneState: Equatable {
    /// 閒置
    case idle
    /// 顯示卡牌效果
    case showingCardEffect(cardType: String)
    /// 等待確認
    case awaitingConfirmation
    /// 顯示揭示資訊
    case showingRevealedInfo
}

/// 手牌區域狀態
enum HandCardsState: Equatable {
    /// 隱藏
    case hidden
    /// 選擇卡牌中
    case selectingCard(availableType: String?)
    /// 卡牌已選擇
    case cardSelected(indices: Set<Int>)
    /// 禁用
    case disabled
}

/// 確認按鈕狀態
enum ConfirmButtonState: Equatable {
    /// 隱藏
    case hidden
    /// 啟用（可點擊）
    case enabled(action: ConfirmActionType)
    /// 禁用（顯示原因）
    case disabled(reason: String)
    /// 載入中
    case loading
}

/// 確認動作類型
enum ConfirmActionType: Equatable {
    /// 確認出牌
    case playCard
    /// 跳過出牌
    case skipCard
    /// 確認目標選擇
    case confirmTarget
    /// 確認揭示結果（靈魂商販等）
    case confirmReveal
    /// 確認搗蛋鬼選擇
    case confirmTricksterChoice
    /// 確認結束回合
    case endTurn
}

// MARK: - ActionPhase Zone Protocol

/// ActionPhase 子區域協議
protocol ActionPhaseSection: View {
    associatedtype ViewModel: ObservableObject
    var viewModel: ViewModel { get }
}
