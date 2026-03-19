//
//  DraftEngine.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - DraftEngine

/// 輪抽引擎
/// 處理忍者牌的輪抽邏輯
nonisolated struct DraftEngine: Sendable {
    
    // MARK: - Initialization
    
    init() {}
    
    // MARK: - Draft Setup
    
    /// 準備輪抽牌組
    /// - Parameter playerCount: 玩家人數
    /// - Returns: 每位玩家的初始手牌 (3張)
    func prepareDraftHands(playerCount: Int) -> [[NinjaCard]] {
        let deck = NinjaCard.generateStandardDeck()
        let cardsPerPlayer = Constants.Game.cardsPerPlayerForDraft
        
        var hands: [[NinjaCard]] = []
        var deckIndex = 0
        
        for _ in 0..<playerCount {
            var hand: [NinjaCard] = []
            for _ in 0..<cardsPerPlayer {
                if deckIndex < deck.count {
                    hand.append(deck[deckIndex])
                    deckIndex += 1
                }
            }
            hands.append(hand)
        }
        
        DomainLog.game("Draft hands prepared for \(playerCount) players")
        return hands
    }
    
    // MARK: - Draft Process
    
    /// 執行輪抽選擇
    /// - Parameters:
    ///   - currentHand: 當前手牌
    ///   - selectedIndex: 選擇保留的牌的索引
    /// - Returns: (保留的牌, 要傳給下一位的牌)
    func selectCard(currentHand: [NinjaCard], selectedIndex: Int) -> (kept: NinjaCard, toPass: [NinjaCard]) {
        guard selectedIndex >= 0 && selectedIndex < currentHand.count else {
            // 預設選第一張
            let kept = currentHand[0]
            let toPass = Array(currentHand.dropFirst())
            return (kept, toPass)
        }
        
        var remaining = currentHand
        let kept = remaining.remove(at: selectedIndex)
        
        DomainLog.game("Card selected: \(kept.type.displayName)")
        return (kept, remaining)
    }
    
    /// 計算輪抽輪數
    /// - Parameter initialHandSize: 初始手牌數
    /// - Returns: 需要的輪抽輪數
    func calculateDraftRounds(initialHandSize: Int = Constants.Game.cardsPerPlayerForDraft) -> Int {
        // 初始 3 張，每輪選 1 張保留，最終保留 2 張
        // 第一輪：選 1 張 (保留 1 張，傳 2 張)
        // 第二輪：收到 2 張，選 1 張 (保留 2 張，傳 1 張)
        // 結束
        return initialHandSize - 1
    }
    
    /// 決定傳牌方向
    /// - Parameter round: 輪抽輪數 (從 1 開始)
    /// - Returns: true 為順時針，false 為逆時針
    func isClockwise(round: Int) -> Bool {
        // 奇數輪順時針，偶數輪逆時針
        round % 2 == 1
    }
    
    /// 取得下一位玩家索引
    /// - Parameters:
    ///   - currentIndex: 當前玩家索引
    ///   - playerCount: 玩家總數
    ///   - clockwise: 是否順時針
    /// - Returns: 下一位玩家索引
    func nextPlayerIndex(currentIndex: Int, playerCount: Int, clockwise: Bool) -> Int {
        if clockwise {
            return (currentIndex + 1) % playerCount
        } else {
            return (currentIndex - 1 + playerCount) % playerCount
        }
    }
}
