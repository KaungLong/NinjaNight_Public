//
//  HonorToken.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import Foundation

// MARK: - HonorToken

/// 榮譽標記
/// 遊戲的勝利資源，累積達到 10 分即可獲得最終勝利
nonisolated struct HonorToken: Identifiable, Codable, Sendable, Equatable, Hashable {
    let id: UUID
    let value: HonorTokenValue

    // MARK: - Initialization

    init(id: UUID = UUID(), value: HonorTokenValue) {
        self.id = id
        self.value = value
    }

    /// 隨機生成一個榮譽標記
    static func random() -> HonorToken {
        HonorToken(value: .random())
    }
}

// MARK: - HonorTokenValue

/// 榮譽標記分數
nonisolated enum HonorTokenValue: Int, Codable, Sendable, CaseIterable {
    case two = 2
    case three = 3
    case four = 4

    /// 顯示文字
    var displayText: String {
        "\(rawValue) 分"
    }

    /// 隨機取得一個分數
    static func random() -> HonorTokenValue {
        allCases.randomElement() ?? .three
    }
}

// MARK: - HonorTokenPool

/// 榮譽標記池
/// 管理遊戲中所有可用的榮譽標記
nonisolated struct HonorTokenPool: Codable, Sendable {
    /// 各分數的剩餘數量
    private(set) var remaining: [HonorTokenValue: Int]

    /// 標記池常數
    enum Constants {
        static let tokensPerValue = 10  // 每種分數各 10 個
    }

    // MARK: - Initialization

    init() {
        remaining = [
            .two: Constants.tokensPerValue,
            .three: Constants.tokensPerValue,
            .four: Constants.tokensPerValue
        ]
    }

    // MARK: - Methods

    /// 從池中抽取一個隨機標記
    /// - Returns: 抽取的標記，若池已空則返回 nil
    mutating func draw() -> HonorToken? {
        // 過濾出還有剩餘的分數
        let availableValues = remaining.filter { $0.value > 0 }.map { $0.key }
        guard let selectedValue = availableValues.randomElement() else {
            return nil
        }

        remaining[selectedValue, default: 0] -= 1
        return HonorToken(value: selectedValue)
    }

    /// 抽取指定數量的標記
    /// - Parameter count: 要抽取的數量
    /// - Returns: 抽取的標記陣列
    mutating func draw(count: Int) -> [HonorToken] {
        var tokens: [HonorToken] = []
        for _ in 0..<count {
            if let token = draw() {
                tokens.append(token)
            }
        }
        return tokens
    }

    /// 將標記放回池中
    /// - Parameter token: 要放回的標記
    mutating func returnToken(_ token: HonorToken) {
        remaining[token.value, default: 0] += 1
    }

    /// 池中剩餘標記總數
    var totalRemaining: Int {
        remaining.values.reduce(0, +)
    }

    /// 池是否已空
    var isEmpty: Bool {
        totalRemaining == 0
    }
}

// MARK: - PlayerHonorTokens

/// 玩家持有的榮譽標記
nonisolated struct PlayerHonorTokens: Codable, Sendable, Equatable {
    /// 持有的標記列表（分數只有自己知道）
    private(set) var tokens: [HonorToken]

    // MARK: - Initialization

    init(tokens: [HonorToken] = []) {
        self.tokens = tokens
    }

    // MARK: - Computed Properties

    /// 標記數量（公開資訊）
    var count: Int {
        tokens.count
    }

    /// 總分數（只有自己知道）
    var totalScore: Int {
        tokens.reduce(0) { $0 + $1.value.rawValue }
    }

    /// 是否達到勝利分數
    var hasWon: Bool {
        totalScore >= GameConstants.winningScore
    }

    // MARK: - Methods

    /// 新增標記
    mutating func add(_ token: HonorToken) {
        tokens.append(token)
    }

    /// 新增多個標記
    mutating func add(_ newTokens: [HonorToken]) {
        tokens.append(contentsOf: newTokens)
    }

    /// 移除指定標記
    /// - Parameter tokenId: 要移除的標記 ID
    /// - Returns: 被移除的標記，若不存在則返回 nil
    mutating func remove(tokenId: UUID) -> HonorToken? {
        guard let index = tokens.firstIndex(where: { $0.id == tokenId }) else {
            return nil
        }
        return tokens.remove(at: index)
    }

    /// 選擇一個標記進行交換（玩家自己選擇）
    /// - Parameter tokenId: 要交換的標記 ID
    /// - Returns: 被選擇的標記
    mutating func selectForExchange(tokenId: UUID) -> HonorToken? {
        remove(tokenId: tokenId)
    }

    /// 被對方指定拿取一個標記
    /// - Parameter tokenId: 被指定的標記 ID
    /// - Returns: 被拿取的標記
    mutating func takeByOpponent(tokenId: UUID) -> HonorToken? {
        remove(tokenId: tokenId)
    }
}

// MARK: - GameConstants

/// 遊戲常數
nonisolated enum GameConstants {
    static let winningScore = 10        // 勝利所需分數
    static let minPlayers = 4           // 最少玩家數
    static let maxPlayers = 11          // 最多玩家數
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension HonorToken {
    static func mock(value: HonorTokenValue = .three) -> HonorToken {
        HonorToken(value: value)
    }
}

nonisolated extension PlayerHonorTokens {
    static func mock(count: Int = 3) -> PlayerHonorTokens {
        let tokens = (0..<count).map { _ in HonorToken.random() }
        return PlayerHonorTokens(tokens: tokens)
    }
}
#endif
