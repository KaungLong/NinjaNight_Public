//
//  CardDeck.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/30.
//

import Foundation

// MARK: - CardDeck

/// 卡牌牌組管理器
/// 管理遊戲中的牌庫和棄牌堆，提供抽牌、棄牌、洗牌等操作
nonisolated struct CardDeck: Codable, Sendable, Equatable {
    
    // MARK: - Properties
    
    /// 剩餘牌庫（未發出的牌）
    private(set) var remaining: [NinjaCard]
    
    /// 棄牌堆（已使用或棄掉的牌）
    private(set) var discardPile: [NinjaCard]
    
    // MARK: - Computed Properties
    
    /// 牌庫剩餘數量
    var remainingCount: Int { remaining.count }
    
    /// 棄牌堆數量
    var discardCount: Int { discardPile.count }
    
    /// 是否為空牌庫
    var isEmpty: Bool { remaining.isEmpty }
    
    // MARK: - Initialization
    
    /// 初始化空牌組
    init() {
        self.remaining = []
        self.discardPile = []
    }
    
    /// 使用現有牌初始化
    init(cards: [NinjaCard]) {
        self.remaining = cards
        self.discardPile = []
    }
    
    /// 使用標準牌組初始化（33 張）
    static func standard() -> CardDeck {
        CardDeck(cards: NinjaCard.generateStandardDeck())
    }
    
    // MARK: - Drawing
    
    /// 從牌庫抽牌
    /// - Parameter count: 抽取數量
    /// - Returns: 抽取的牌（可能少於要求數量）
    mutating func draw(count: Int) -> [NinjaCard] {
        let drawCount = min(count, remaining.count)
        let drawnCards = Array(remaining.prefix(drawCount))
        remaining.removeFirst(drawCount)
        return drawnCards
    }
    
    /// 抽取指定類型的牌
    /// - Parameter type: 卡牌類型
    /// - Returns: 找到的牌，若無則返回 nil
    mutating func draw(type: NinjaCardType) -> NinjaCard? {
        guard let index = remaining.firstIndex(where: { $0.type == type }) else {
            return nil
        }
        return remaining.remove(at: index)
    }
    
    // MARK: - Discarding
    
    /// 將卡牌放入棄牌堆
    /// - Parameter cards: 要棄掉的牌
    mutating func discard(_ cards: [NinjaCard]) {
        discardPile.append(contentsOf: cards)
    }
    
    /// 將單張卡牌放入棄牌堆
    /// - Parameter card: 要棄掉的牌
    mutating func discard(_ card: NinjaCard) {
        discardPile.append(card)
    }
    
    // MARK: - Retrieval from Discard
    
    /// 從棄牌堆取回卡牌（掘墓人效果）
    /// - Parameter predicate: 篩選條件
    /// - Returns: 符合條件的牌，若無則返回 nil
    mutating func retrieveFromDiscard(where predicate: (NinjaCard) -> Bool) -> NinjaCard? {
        guard let index = discardPile.firstIndex(where: predicate) else {
            return nil
        }
        return discardPile.remove(at: index)
    }
    
    /// 從棄牌堆取回指定 ID 的卡牌
    /// - Parameter id: 卡牌 ID
    /// - Returns: 找到的牌，若無則返回 nil
    mutating func retrieveFromDiscard(id: UUID) -> NinjaCard? {
        retrieveFromDiscard { $0.id == id }
    }
    
    /// 查看棄牌堆中符合條件的牌（不移除）
    /// - Parameter predicate: 篩選條件
    /// - Returns: 符合條件的牌列表
    func peekDiscard(where predicate: (NinjaCard) -> Bool) -> [NinjaCard] {
        discardPile.filter(predicate)
    }
    
    // MARK: - Shuffling
    
    /// 洗牌（僅洗剩餘牌庫）
    mutating func shuffle() {
        remaining.shuffle()
    }
    
    /// 將棄牌堆洗回牌庫
    mutating func reshuffleDiscardIntoDeck() {
        remaining.append(contentsOf: discardPile)
        discardPile.removeAll()
        remaining.shuffle()
    }
    
    // MARK: - Reset
    
    /// 重置為標準牌組
    mutating func reset() {
        remaining = NinjaCard.generateStandardDeck()
        discardPile = []
    }
    
    /// 清空所有牌
    mutating func clear() {
        remaining = []
        discardPile = []
    }
}

// MARK: - Debug Helpers

#if DEBUG
nonisolated extension CardDeck {
    /// 牌庫狀態描述
    var debugDescription: String {
        "CardDeck(remaining: \(remainingCount), discard: \(discardCount))"
    }
    
    /// 生成測試用牌組
    static func mock(remainingCount: Int = 10, discardCount: Int = 5) -> CardDeck {
        var deck = CardDeck()
        let allCards = NinjaCard.generateStandardDeck()
        deck.remaining = Array(allCards.prefix(remainingCount))
        deck.discardPile = Array(allCards.dropFirst(remainingCount).prefix(discardCount))
        return deck
    }
}
#endif
