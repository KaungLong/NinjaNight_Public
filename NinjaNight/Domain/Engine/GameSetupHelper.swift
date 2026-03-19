//
//  GameSetupHelper.swift
//  NinjaNight
//
//  遊戲設置輔助工具
//  負責生成牌堆、分配陣營等核心邏輯
//

import Foundation

nonisolated struct HostPreAssignedCardPreset: Codable, Equatable, Sendable {
    let type: NinjaCardType
    let number: Int?
    
    var resolvedNumber: Int {
        if type.isActiveCard {
            let value = number ?? 1
            return min(max(value, 1), 6)
        }
        return 0
    }
    
    var displayText: String {
        if type.isActiveCard, number == nil {
            if type == .trickster {
                return "\(type.displayName)#*(任意騙徒)"
            }
            return "\(type.displayName)#*"
        }

        if type == .trickster {
            let effectName = TricksterEffect(rawValue: resolvedNumber)?.displayName ?? "未知效果"
            return "\(type.displayName)#\(resolvedNumber)(\(effectName))"
        }
        return "\(type.displayName)#\(resolvedNumber)"
    }
}

nonisolated enum GameSetupHelper {
    
    // MARK: - Debug/Test Configuration
    
    #if DEBUG
    /// 測試用：Host 預先指定的精確卡牌（類型 + 編號）
    /// 設置後，會優先使用這個設定；舊設定 hostPreAssignedCardTypes 會當作 fallback。
    nonisolated(unsafe) static var hostPreAssignedCards: [HostPreAssignedCardPreset]? = nil
    
    /// 測試用：Host 預先指定的卡牌類型（最多 3 張）
    /// 設置後，這些卡牌會優先分配給房主的初始發牌中
    /// 設為 nil 或空陣列關閉此功能（已由 hostPreAssignedCards 取代，保留相容）
    nonisolated(unsafe) static var hostPreAssignedCardTypes: [NinjaCardType]? = nil  // 設為 nil 關閉預分配
    
    /// 測試用：指定特定卡牌編號（僅騙徒需要，因為騙徒 1-6 有不同效果）
    /// 設為 nil 則使用編號 1（已由 hostPreAssignedCards 取代，保留相容）
    nonisolated(unsafe) static var hostPreAssignedCardNumber: Int? = nil  // 設為 nil 關閉預分配
    
    /// 測試用：Host 是否跳過輪抽直接保留預分配的牌
    /// 設為 true 時，房主的預分配牌會直接成為最終手牌，不經過輪抽階段
    /// 設為 false 時，房主會正常參與輪抽，但初始發牌包含預分配的牌
    nonisolated(unsafe) static var hostSkipsDraft: Bool = false  // 保持正常輪抽流程
    #else
    nonisolated(unsafe) static var hostPreAssignedCards: [HostPreAssignedCardPreset]? = nil
    
    /// 生產環境：不預分配卡牌
    nonisolated(unsafe) static var hostPreAssignedCardTypes: [NinjaCardType]? = nil
    
    /// 生產環境：不指定編號
    nonisolated(unsafe) static var hostPreAssignedCardNumber: Int? = nil
    
    /// 生產環境：不跳過輪抽
    nonisolated(unsafe) static var hostSkipsDraft: Bool = false
    #endif
    
    static func resolvedHostPreAssignedPresets(limit: Int? = nil) -> [HostPreAssignedCardPreset] {
        let presets: [HostPreAssignedCardPreset]
        if let assignedCards = hostPreAssignedCards, !assignedCards.isEmpty {
            presets = assignedCards
        } else if let legacyTypes = hostPreAssignedCardTypes, !legacyTypes.isEmpty {
            presets = legacyTypes.map { type in
                let legacyNumber: Int?
                if type.isActiveCard {
                    legacyNumber = hostPreAssignedCardNumber
                } else {
                    legacyNumber = 0
                }
                return HostPreAssignedCardPreset(type: type, number: legacyNumber)
            }
        } else {
            presets = []
        }
        
        guard let limit else { return presets }
        return Array(presets.prefix(limit))
    }
    
    static func resolvedHostPreAssignedCards(limit: Int) -> [NinjaCard] {
        resolvedHostPreAssignedPresets(limit: limit).map {
            NinjaCard(type: $0.type, number: $0.resolvedNumber)
        }
    }
    
    /// 生成並洗混牌堆
    static func generateDeck() -> [NinjaCard] {
        // 使用標準牌組生成邏輯（確保所有卡牌都有正確編號 1-6）
        // 共 33 張牌
        return NinjaCard.generateStandardDeck()
    }
    
    /// 生成牌堆並為 Host 預先分配指定卡牌
    /// - Parameters:
    ///   - hostId: 房主的 Player ID
    ///   - allPlayerIds: 所有玩家 ID（按順序，第一個應為房主）
    /// - Returns: 每位玩家的初始手牌 Dictionary [PlayerId: [NinjaCard]]
    static func generateHandsWithHostPreAssignment(
        hostId: String,
        allPlayerIds: [String],
        cardsPerPlayer: Int = 3
    ) -> [String: [NinjaCard]] {
        var deck = NinjaCard.generateStandardDeck()
        var hands: [String: [NinjaCard]] = [:]
        let resolvedHostId: String = {
            if allPlayerIds.contains(hostId) {
                return hostId
            }
            if let fallback = allPlayerIds.first {
                DomainLog.warning("⚠️ [Debug] Host ID \(hostId) not found in allPlayerIds, fallback to \(fallback)")
                return fallback
            }
            return hostId
        }()
        
        let preAssigned = resolvedHostPreAssignedPresets(limit: cardsPerPlayer)
        
        // 如果有指定 Host 預先卡牌
        if !preAssigned.isEmpty {
            var hostHand: [NinjaCard] = []
            
            // 從牌堆中挑出指定類型的卡牌給 Host
            for preset in preAssigned {
                let matchCondition: (NinjaCard) -> Bool = { card in
                    guard card.type == preset.type else { return false }
                    
                    if preset.type.isActiveCard {
                        if let requiredNumber = preset.number {
                            return card.number == min(max(requiredNumber, 1), 6)
                        }
                        return true
                    }
                    
                    return card.number == 0
                }
                
                if let index = deck.firstIndex(where: matchCondition) {
                    let card = deck.remove(at: index)
                    hostHand.append(card)
                    DomainLog.gameImportant("🎯 [Debug] Pre-assigned \(preset.type.displayName) #\(card.number) to host")
                } else {
                    DomainLog.warning("⚠️ [Debug] Card \(preset.displayText) not found in deck")
                }
            }
            
            // 如果預先指定的不足 cardsPerPlayer 張，從剩餘牌堆補充
            while hostHand.count < cardsPerPlayer && !deck.isEmpty {
                hostHand.append(deck.removeFirst())
            }
            
            hands[resolvedHostId] = hostHand
            DomainLog.gameImportant("🎯 [Debug] Host hand: \(hostHand.map { "\($0.type.displayName)#\($0.number)" })")
        }
        
        // 為其他玩家分配卡牌
        for playerId in allPlayerIds {
            if hands[playerId] == nil {
                let hand = Array(deck.prefix(cardsPerPlayer))
                if deck.count >= cardsPerPlayer {
                    deck.removeFirst(cardsPerPlayer)
                }
                hands[playerId] = hand
            }
        }
        
        return hands
    }
    
    /// 生成陣營分配
    static func generateFactions(for playerCount: Int) -> [(String, Int)] {
        var factions: [(String, Int)] = []
        
        if playerCount % 2 == 1 {
            // 奇數：加入浪人
            factions.append(("ronin", 0))
        }
        
        let perFaction = (playerCount - factions.count) / 2
        
        // 加入蓮花
        for i in 1...perFaction {
            factions.append(("lotus", i))
        }
        
        // 加入仙鶴
        for i in 1...perFaction {
            factions.append(("crane", i))
        }
        
        return factions.shuffled()
    }
}
