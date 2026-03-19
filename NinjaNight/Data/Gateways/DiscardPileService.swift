//
//  DiscardPileService.swift
//  NinjaNight
//
//  Created by Claude on 2026/02/10.
//

import Foundation
@preconcurrency import FirebaseDatabase

// MARK: - Protocol

protocol DiscardPileServiceProtocol {
    /// 更新 Host 權限（Host 轉移時動態切換）
    func updateHostMode(_ isHost: Bool)

    /// 添加卡牌到棄牌堆
    func addToDiscardPile(_ cards: [NinjaCard]) async throws

    /// 獲取棄牌堆所有卡牌
    func getDiscardPile() async throws -> [NinjaCard]

    /// 從棄牌堆移除指定卡牌
    func removeFromDiscardPile(cardId: UUID) async throws -> NinjaCard?

    /// 清空棄牌堆（每輪結束時調用）
    func clearDiscardPile() async throws
}

// MARK: - Implementation

@MainActor
final class DiscardPileService: DiscardPileServiceProtocol {

    // MARK: - Properties

    private let database: DatabaseReference
    private let gameId: String
    private var isHost: Bool

    // MARK: - Initialization

    init(database: DatabaseReference, gameId: String, isHost: Bool) {
        self.database = database
        self.gameId = gameId
        self.isHost = isHost
    }

    func updateHostMode(_ isHost: Bool) {
        self.isHost = isHost
    }

    // MARK: - Public Methods

    func addToDiscardPile(_ cards: [NinjaCard]) async throws {
        guard isHost else { throw GameSyncError.notHost }

        let discardPath = FirebasePaths.discardPile(gameId)
        let discardRef = database.child(discardPath)

        // 讀取現有棄牌堆
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: discardPath)
        var existingCards: [[String: Any]] = snapshot.value as? [[String: Any]] ?? []

        // 添加新卡牌
        for card in cards {
            let cardData = try encodeToDict(card)
            existingCards.append(cardData)
        }

        try await discardRef.setValue(existingCards)
        Logger.gameImportant("🗑️ [DiscardPile] Added \(cards.count) cards, total: \(existingCards.count)")
    }

    func getDiscardPile() async throws -> [NinjaCard] {
        let discardPath = FirebasePaths.discardPile(gameId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: discardPath)

        guard let cardsData = snapshot.value as? [[String: Any]] else {
            Logger.game("🗑️ [DiscardPile] Empty or no data")
            return []
        }

        var cards: [NinjaCard] = []
        for cardDict in cardsData {
            if let data = try? JSONSerialization.data(withJSONObject: cardDict),
               let card = try? JSONDecoder().decode(NinjaCard.self, from: data) {
                cards.append(card)
            }
        }

        Logger.game("🗑️ [DiscardPile] Retrieved \(cards.count) cards")
        return cards
    }

    func removeFromDiscardPile(cardId: UUID) async throws -> NinjaCard? {
        guard isHost else { throw GameSyncError.notHost }

        let discardPath = FirebasePaths.discardPile(gameId)
        let discardRef = database.child(discardPath)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: discardPath)

        guard var cardsData = snapshot.value as? [[String: Any]] else {
            Logger.warning("⚠️ [DiscardPile] No cards to remove from")
            return nil
        }

        // 找到並移除指定卡牌
        var removedCard: NinjaCard?
        if let index = cardsData.firstIndex(where: { ($0["id"] as? String) == cardId.uuidString }) {
            let removedData = cardsData.remove(at: index)
            if let data = try? JSONSerialization.data(withJSONObject: removedData),
               let card = try? JSONDecoder().decode(NinjaCard.self, from: data) {
                removedCard = card
            }
        }

        // 更新 Firebase
        try await discardRef.setValue(cardsData.isEmpty ? nil : cardsData)

        if let card = removedCard {
            Logger.gameImportant("🗑️ [DiscardPile] Removed \(card.type.displayName) #\(card.number), remaining: \(cardsData.count)")
        }

        return removedCard
    }

    func clearDiscardPile() async throws {
        guard isHost else { throw GameSyncError.notHost }

        let discardRef = database.child(FirebasePaths.discardPile(gameId))
        try await discardRef.removeValue()

        Logger.gameImportant("🗑️ [DiscardPile] Cleared")
    }

    // MARK: - Private Helpers

    private func encodeToDict<T: Encodable>(_ value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GameSyncError.encodingFailed
        }
        return dict
    }
}
