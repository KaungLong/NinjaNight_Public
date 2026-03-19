//
//  NinjaCard.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - NinjaCard

/// 忍者牌
/// 玩家在輪抽階段選擇保留的牌，於行動階段使用
nonisolated struct NinjaCard: Identifiable, Codable, Sendable, Equatable, Hashable {
    let id: UUID
    let type: NinjaCardType
    let number: Int  // 牌面數字 1-6，用於結算順序；特殊牌為 0

    // MARK: - Initialization

    init(id: UUID = UUID(), type: NinjaCardType, number: Int = 0) {
        self.id = id
        self.type = type
        self.number = number
    }
}

// MARK: - NinjaCard Extensions

nonisolated extension NinjaCard {
    /// 顯示文字
    var displayText: String {
        if type.isActiveCard && number > 0 {
            return "\(type.displayName) \(number)"
        }
        return type.displayName
    }

    /// 詳細顯示文字（含效果）
    var detailedDisplayText: String {
        if type == .trickster, let effect = tricksterEffect {
            return "\(type.displayName) \(number) - \(effect.displayName)"
        }
        return displayText
    }

    /// 效果描述（騙徒顯示具體效果，其他牌顯示類型效果）
    var effectDescription: String {
        if type == .trickster, let effect = tricksterEffect {
            return effect.description
        }
        return type.effectDescription
    }

    /// 是否為被動牌（不需要主動使用）
    var isPassive: Bool {
        type.isPassiveCard
    }

    /// 是否為反制牌
    var isCounter: Bool {
        type.isCounterCard
    }

    /// 是否需要選擇目標
    var requiresTarget: Bool {
        switch type {
        case .spy, .hermit, .blindAssassin, .jonin:
            return true
        case .trickster:
            // 騙徒根據效果決定
            return tricksterEffect?.requiresTarget ?? false
        case .mastermind, .martyr, .reflector:
            return false
        }
    }

    /// 騙徒效果（僅騙徒牌有效）
    var tricksterEffect: TricksterEffect? {
        guard type == .trickster, number >= 1, number <= 6 else { return nil }
        return TricksterEffect(rawValue: number)
    }

    /// 映射為 CardEffect（用於目標驗證）
    var cardEffect: CardEffect {
        switch type {
        case .spy:           return .spy
        case .hermit:        return .hermit
        case .blindAssassin: return .blindAssassin
        case .jonin:         return .jonin
        case .trickster:
            guard let effect = tricksterEffect else {
                assertionFailure("Invalid trickster number: \(number)")
                return .trickster(.shapeshifter)
            }
            return .trickster(effect)
        case .martyr:        return .martyr
        case .reflector:     return .reflector
        case .mastermind:    return .spy // Mastermind 不參與主動執行，fallback
        }
    }

    /// 結算優先順序（數字越小越先執行）
    var executionPriority: Int {
        // 主要牌依編號結算，特殊牌不參與主動結算
        guard type.isActiveCard else { return Int.max }
        return number
    }
}

// MARK: - NinjaCard Generation

nonisolated extension NinjaCard {
    /// 牌組常數
    enum DeckConstants {
        static let cardsPerActiveType = 6    // 每種主要牌 6 張
        static let totalCards = 33           // 總牌數
        static let cardsPerPlayer = 3        // 每人發牌數
        static let cardsToKeep = 2           // 每人保留牌數
    }

    /// 標準遊戲牌組構成（共 33 張）
    /// - 密探 x6 (編號 1-6)
    /// - 隱士 x6 (編號 1-6)
    /// - 騙徒 x6 (編號 1-6，對應六種效果)
    /// - 盲眼刺客 x6 (編號 1-6)
    /// - 上忍 x6 (編號 1-6)
    /// - 首腦 x1
    /// - 殉道者 x1
    /// - 還施僧 x1
    static func generateStandardDeck() -> [NinjaCard] {
        var cards: [NinjaCard] = []

        // 主要牌：各 6 張，編號 1-6
        let activeTypes: [NinjaCardType] = [.spy, .hermit, .trickster, .blindAssassin, .jonin]
        for type in activeTypes {
            for number in 1...DeckConstants.cardsPerActiveType {
                cards.append(NinjaCard(type: type, number: number))
            }
        }

        // 特殊牌：各 1 張，編號 0
        cards.append(NinjaCard(type: .mastermind, number: 0))
        cards.append(NinjaCard(type: .martyr, number: 0))
        cards.append(NinjaCard(type: .reflector, number: 0))

        assert(cards.count == DeckConstants.totalCards, "牌組數量應為 \(DeckConstants.totalCards) 張")

        return cards.shuffled()
    }

    /// 根據玩家人數決定發牌數量
    static func cardsPerPlayer(playerCount: Int) -> Int {
        return DeckConstants.cardsPerPlayer
    }

    /// 計算最大支援玩家數
    static var maxPlayerCount: Int {
        DeckConstants.totalCards / DeckConstants.cardsPerPlayer  // 33 / 3 = 11
    }

    /// 計算棄牌堆大小（輪抽後）
    static func discardPileSize(playerCount: Int) -> Int {
        // 每人發 3 張，保留 2 張，棄 1 張
        return playerCount
    }

    /// 計算未使用牌數
    static func unusedCardsCount(playerCount: Int) -> Int {
        let dealtCards = playerCount * DeckConstants.cardsPerPlayer
        return DeckConstants.totalCards - dealtCards
    }
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension NinjaCard {
    static func mock(type: NinjaCardType = .spy, number: Int = 1) -> NinjaCard {
        NinjaCard(id: UUID(), type: type, number: number)
    }

    /// 生成測試用手牌
    static func mockHand(count: Int = 2) -> [NinjaCard] {
        let types: [NinjaCardType] = [.spy, .hermit, .trickster, .blindAssassin, .jonin]
        return (0..<count).map { i in
            NinjaCard(type: types[i % types.count], number: (i % 6) + 1)
        }
    }
}
#endif
