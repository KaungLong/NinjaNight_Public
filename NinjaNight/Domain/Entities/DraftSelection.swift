//
//  DraftSelection.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/27.
//

import Foundation

// MARK: - DraftSelection

/// 輪抽選擇資料
/// 記錄玩家在輪抽階段的選擇
nonisolated struct DraftSelection: Codable, Sendable {
    let playerId: String
    let round: Int
    let selectedCardIndex: Int
    let keptCard: NinjaCard
    let cardsToPass: [NinjaCard]
    let timestamp: Date
    
    init(
        playerId: String,
        round: Int,
        selectedCardIndex: Int,
        keptCard: NinjaCard,
        cardsToPass: [NinjaCard],
        timestamp: Date = Date()
    ) {
        self.playerId = playerId
        self.round = round
        self.selectedCardIndex = selectedCardIndex
        self.keptCard = keptCard
        self.cardsToPass = cardsToPass
        self.timestamp = timestamp
    }
}

// MARK: - DraftRoundState

/// 輪抽回合狀態
/// 追蹤該回合所有玩家的選擇狀態
nonisolated struct DraftRoundState: Codable, Sendable {
    let round: Int
    var selections: [String: DraftSelection]  // key = playerId
    var isComplete: Bool
    
    init(round: Int) {
        self.round = round
        self.selections = [:]
        self.isComplete = false
    }
    
    /// 檢查是否所有玩家都已完成選擇
    func allPlayersComplete(playerIds: [String]) -> Bool {
        playerIds.allSatisfy { selections[$0] != nil }
    }
}
