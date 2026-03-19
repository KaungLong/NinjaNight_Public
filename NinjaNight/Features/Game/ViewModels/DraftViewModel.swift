//
//  DraftViewModel.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Combine

// MARK: - DraftPhase

/// 輪抽階段狀態
enum DraftPhase: Equatable {
    case initialDeal        // 初始發牌
    case selectFirst        // 第一輪選擇（3 選 1）
    case waitingForPass     // 等待傳牌
    case selectSecond       // 第二輪選擇（2 選 1）
    case discarding         // 棄牌
    case complete           // 完成
}

// MARK: - DraftViewModel

/// 輪抽 ViewModel
@MainActor
final class DraftViewModel: ObservableObject {

    // MARK: - Published Properties

    @Published var currentHand: [NinjaCard] = []
    @Published var keptCards: [NinjaCard] = []
    @Published var selectedIndex: Int?
    @Published var round: Int = 1
    @Published var isWaiting = false
    @Published var phase: DraftPhase = .initialDeal

    /// 傳給下家的牌（用於動畫）
    @Published var passingCards: [NinjaCard] = []

    /// 棄置的牌
    @Published var discardedCard: NinjaCard?

    // MARK: - Player Context

    /// 所有玩家（用於計算上/下家）
    let allPlayers: [Player]
    /// 自己的 ID
    let playerId: String

    /// 輪抽完成回調
    var onDraftComplete: (([NinjaCard]) -> Void)?

    /// 傳牌回調（傳遞給下家的牌，以及本次選擇的 index 和保留的牌）
    var onPassCards: ((_ cardsToPass: [NinjaCard], _ selectedIndex: Int, _ keptCard: NinjaCard) -> Void)?
    
    /// Round 2 選擇回調（保留的牌、棄置的牌、選擇的 index）
    var onRound2Selection: ((_ keptCard: NinjaCard, _ discardedCard: NinjaCard, _ selectedIndex: Int) -> Void)?

    // MARK: - Dependencies

    private let draftEngine: DraftEngine

    /// 遊戲日誌服務（從 GameViewModel 注入）
    weak var gameLogService: GameLogService?

    // MARK: - Initialization

    init(draftEngine: DraftEngine, allPlayers: [Player] = [], playerId: String = "") {
        self.draftEngine = draftEngine
        self.allPlayers = allPlayers
        self.playerId = playerId
        Logger.ui("DraftViewModel initialized with \(allPlayers.count) players")
    }

    // MARK: - Game Flow

    /// 開始輪抽流程
    /// - Parameters:
    ///   - initialHand: 當前手牌
    func startDraft(with initialHand: [NinjaCard]) {
        currentHand = initialHand
        
        // 每次進入全新的輪抽階段（新的遊戲回合），都要重置
        keptCards = []
        
        self.round = 1 // 這是 Draft 內部的輪次 (Step 1)
        phase = .selectFirst
        isWaiting = false
        selectedIndex = nil

        Logger.game("📋 DraftViewModel started with \(initialHand.count) cards. State reset.")
    }

    // MARK: - Actions

    func selectCard(at index: Int) {
        guard index >= 0 && index < currentHand.count else { return }
        selectedIndex = index
        Logger.game("Draft card selected at index: \(index)")
    }

    func confirmSelection() {
        guard let index = selectedIndex,
              index < currentHand.count else { return }

        let selectedCard = currentHand[index]

        switch phase {
        case .selectFirst:
            // 第一輪：選 1 張保留，2 張傳給下家
            keptCards.append(selectedCard)
            var remaining = currentHand
            remaining.remove(at: index)
            passingCards = remaining

            // 保存 index 再清除
            let savedIndex = index

            phase = .waitingForPass
            selectedIndex = nil
            currentHand = []  // 清空手牌，阻止 UI 交互
            isWaiting = true

            Logger.game("Round 1 - Kept: \(selectedCard.displayText), Passing: \(remaining.count) cards")

            // 記錄日誌
            let myName = allPlayers.first(where: { $0.id == playerId })?.displayName ?? ""
            gameLogService?.logDraftKept(playerId: playerId, playerName: myName, cardName: selectedCard.displayText, round: 1)
            if let targetName = passToPlayerName {
                gameLogService?.logDraftPassed(playerId: playerId, playerName: myName, targetName: targetName, cardCount: remaining.count, round: 1)
            }

            // 通知 GameViewModel 處理傳牌（傳遞 index 和 keptCard）
            onPassCards?(remaining, savedIndex, selectedCard)

        case .selectSecond:
            // 第二輪：選 1 張保留，1 張棄置
            keptCards.append(selectedCard)
            var remaining = currentHand
            remaining.remove(at: index)
            let cardToDiscard = remaining.first!
            discardedCard = cardToDiscard

            // 保存 index 再進入等待狀態
            let savedIndex = index
            
            phase = .discarding
            selectedIndex = nil
            currentHand = []  // 🔴 P0 修復：清空手牌，阻止 SwiftUI 重繪前的 re-selection
            isWaiting = true  // 等待所有玩家完成 Round 2

            Logger.game("Round 2 - Kept: \(selectedCard.displayText), Discarding: \(cardToDiscard.displayText)")

            // 記錄日誌
            let myName = allPlayers.first(where: { $0.id == playerId })?.displayName ?? ""
            gameLogService?.logDraftKept(playerId: playerId, playerName: myName, cardName: selectedCard.displayText, round: 2)

            // 通知 GameViewModel 處理 Round 2 選擇（同步到 Firebase）
            onRound2Selection?(selectedCard, cardToDiscard, savedIndex)

        default:
            break
        }
    }

    /// 接收從上家傳來的牌
    func receiveCards(_ cards: [NinjaCard]) {
        currentHand = cards
        isWaiting = false
        round = 2
        phase = .selectSecond
        passingCards = []

        Logger.game("Received \(cards.count) cards for round \(round)")

        // 記錄日誌
        let myName = allPlayers.first(where: { $0.id == playerId })?.displayName ?? ""
        if let sourceName = receiveFromPlayerName {
            gameLogService?.logDraftReceived(playerId: playerId, playerName: myName, sourceName: sourceName, cardCount: cards.count)
        }
    }
    
    /// 更新保留的牌（非房主從 Firebase 收到最終手牌時使用）
    func updateKeptCards(_ cards: [NinjaCard]) {
        keptCards = cards
        Logger.game("Updated kept cards from Firebase: \(cards.map { $0.displayText })")
    }
    
    /// 完成輪抽（由 GameViewModel 在所有玩家完成 Round 2 後呼叫）
    func finalizeDraft() {
        isWaiting = false
        completeDraft()
    }

    private func completeDraft() {
        phase = .complete

        Logger.game("Draft complete! Final hand: \(keptCards.map { $0.displayText })")

        // 通知完成
        onDraftComplete?(keptCards)
    }

    // MARK: - Computed Properties

    /// 自己在玩家列表中的索引
    private var myIndex: Int? {
        allPlayers.firstIndex(where: { $0.id == playerId })
    }

    /// R1：傳牌目標玩家名稱（順時針下家）
    var passToPlayerName: String? {
        guard let myIdx = myIndex, allPlayers.count > 1 else { return nil }
        let nextIdx = draftEngine.nextPlayerIndex(currentIndex: myIdx, playerCount: allPlayers.count, clockwise: true)
        return allPlayers[nextIdx].displayName
    }

    /// R1：接收來源玩家名稱（逆時針方向=順時針上家）
    /// R2：牌的來源也是同一位玩家
    var receiveFromPlayerName: String? {
        guard let myIdx = myIndex, allPlayers.count > 1 else { return nil }
        let prevIdx = draftEngine.nextPlayerIndex(currentIndex: myIdx, playerCount: allPlayers.count, clockwise: false)
        return allPlayers[prevIdx].displayName
    }

    /// 當前階段說明
    var phaseDescription: String {
        switch phase {
        case .initialDeal:
            return "準備輪抽..."
        case .selectFirst:
            if let target = passToPlayerName {
                return "保留 1 張，剩餘傳給「\(target)」"
            }
            return "保留 1 張，剩餘傳給下家"
        case .waitingForPass:
            return "等待其他玩家..."
        case .selectSecond:
            if let source = receiveFromPlayerName {
                return "從「\(source)」傳來的牌中保留 1 張"
            }
            return "從上家傳來的牌中保留 1 張"
        case .discarding:
            return "棄置剩餘的牌..."
        case .complete:
            return "輪抽完成！"
        }
    }

    /// 確認按鈕文字
    var confirmButtonText: String {
        switch phase {
        case .selectFirst:
            return "保留這張並送出"
        case .selectSecond:
            return "保留這張並完成"
        default:
            return "確認"
        }
    }

    /// 是否可以確認選擇
    var canConfirm: Bool {
        selectedIndex != nil && !isWaiting && (phase == .selectFirst || phase == .selectSecond)
    }
}
