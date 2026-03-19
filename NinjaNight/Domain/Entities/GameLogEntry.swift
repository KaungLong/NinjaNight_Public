//
//  GameLogEntry.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/30.
//
//  Factory methods split into:
//    GameLogEntry+PhaseEvents.swift      — phase / draft / connection
//    GameLogEntry+CardEffects.swift      — card / execution / attack
//    GameLogEntry+TricksterEffects.swift — trickster effects
//    GameLogEntry+CombatLogs.swift       — combat results / jonin / round / debug
//

import Foundation

// MARK: - GameLogEntry

/// 遊戲日誌條目
/// 記錄遊戲中的所有公開事件，用於遊戲 Log 面板和即時公告
/// 支援可見性控制：不同玩家看到不同內容
nonisolated struct GameLogEntry: Codable, Sendable, Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let type: GameLogType
    let actorId: String        // 執行者 ID
    let actorName: String      // 執行者顯示名稱
    let targetIds: [String]?   // 目標 ID（可多個）
    let targetNames: [String]? // 目標顯示名稱
    let cardType: NinjaCardType?  // 使用的牌類型
    let cardNumber: Int?       // 牌編號
    let isHighlight: Bool      // 是否需要特別強調（即時公告）
    var round: Int             // 發生輪次（預設為 1，由 GameSyncService 自動填入）

    // MARK: - Visibility Properties

    /// 公開訊息（所有人可見）
    let publicMessage: String

    /// 完整訊息（限定可見，含敏感結果）
    let privateMessage: String?

    /// 可看到完整訊息的玩家 ID
    let visibleToPlayerIds: Set<String>

    // MARK: - Computed Properties

    /// 向後相容：預設訊息（回傳公開訊息）
    var message: String {
        publicMessage
    }

    // MARK: - Display Methods

    /// 根據當前玩家 ID 和遊戲狀態決定顯示內容
    func displayMessage(viewerId: String, isGameEnded: Bool) -> String {
        if isGameEnded, let privateMsg = privateMessage {
            return privateMsg
        }
        if visibleToPlayerIds.contains(viewerId), let privateMsg = privateMessage {
            return privateMsg
        }
        return publicMessage
    }

    // MARK: - Initialization

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        type: GameLogType,
        actorId: String,
        actorName: String,
        targetIds: [String]? = nil,
        targetNames: [String]? = nil,
        cardType: NinjaCardType? = nil,
        cardNumber: Int? = nil,
        publicMessage: String,
        privateMessage: String? = nil,
        visibleToPlayerIds: Set<String> = [],
        isHighlight: Bool = true,
        round: Int = 1
    ) {
        self.id = id
        self.timestamp = timestamp
        self.type = type
        self.actorId = actorId
        self.actorName = actorName
        self.targetIds = targetIds
        self.targetNames = targetNames
        self.cardType = cardType
        self.cardNumber = cardNumber
        self.publicMessage = publicMessage
        self.privateMessage = privateMessage
        self.visibleToPlayerIds = visibleToPlayerIds
        self.isHighlight = isHighlight
        self.round = round
    }

    /// 向後相容的初始化方法（使用 message 參數）
    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        type: GameLogType,
        actorId: String,
        actorName: String,
        targetIds: [String]? = nil,
        targetNames: [String]? = nil,
        cardType: NinjaCardType? = nil,
        cardNumber: Int? = nil,
        message: String,
        isHighlight: Bool = true,
        round: Int = 1
    ) {
        self.init(
            id: id,
            timestamp: timestamp,
            type: type,
            actorId: actorId,
            actorName: actorName,
            targetIds: targetIds,
            targetNames: targetNames,
            cardType: cardType,
            cardNumber: cardNumber,
            publicMessage: message,
            privateMessage: nil,
            visibleToPlayerIds: [],
            isHighlight: isHighlight,
            round: round
        )
    }

    // MARK: - Codable

    enum CodingKeys: String, CodingKey {
        case id, timestamp, type
        case actorId, actorName
        case targetIds, targetNames
        case cardType, cardNumber
        case publicMessage, privateMessage, visibleToPlayerIds
        case isHighlight
        case round
    }

    /// 自定義解碼：處理 visibleToPlayerIds 可能缺失的情況
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        timestamp = try container.decode(Date.self, forKey: .timestamp)
        type = try container.decode(GameLogType.self, forKey: .type)
        actorId = try container.decode(String.self, forKey: .actorId)
        actorName = try container.decode(String.self, forKey: .actorName)
        targetIds = try container.decodeIfPresent([String].self, forKey: .targetIds)
        targetNames = try container.decodeIfPresent([String].self, forKey: .targetNames)
        cardType = try container.decodeIfPresent(NinjaCardType.self, forKey: .cardType)
        cardNumber = try container.decodeIfPresent(Int.self, forKey: .cardNumber)
        publicMessage = try container.decode(String.self, forKey: .publicMessage)
        privateMessage = try container.decodeIfPresent(String.self, forKey: .privateMessage)
        isHighlight = try container.decode(Bool.self, forKey: .isHighlight)
        round = try container.decodeIfPresent(Int.self, forKey: .round) ?? 1

        // visibleToPlayerIds 可能缺失（向後相容）
        if let visibleIds = try container.decodeIfPresent([String].self, forKey: .visibleToPlayerIds) {
            visibleToPlayerIds = Set(visibleIds)
        } else {
            visibleToPlayerIds = []
        }
    }

    /// 自定義編碼：將 Set 轉為 Array
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(id, forKey: .id)
        try container.encode(timestamp, forKey: .timestamp)
        try container.encode(type, forKey: .type)
        try container.encode(actorId, forKey: .actorId)
        try container.encode(actorName, forKey: .actorName)
        try container.encodeIfPresent(targetIds, forKey: .targetIds)
        try container.encodeIfPresent(targetNames, forKey: .targetNames)
        try container.encodeIfPresent(cardType, forKey: .cardType)
        try container.encodeIfPresent(cardNumber, forKey: .cardNumber)
        try container.encode(publicMessage, forKey: .publicMessage)
        try container.encodeIfPresent(privateMessage, forKey: .privateMessage)
        try container.encode(isHighlight, forKey: .isHighlight)
        try container.encode(round, forKey: .round)
        try container.encode(Array(visibleToPlayerIds), forKey: .visibleToPlayerIds)
    }
}

// MARK: - GameLogType

/// 遊戲日誌類型
nonisolated enum GameLogType: String, Codable, Sendable, CaseIterable {
    // 階段相關
    case phaseStarted       // 階段開始
    case phaseEnded         // 階段結束
    case gameFinished       // 遊戲結束摘要
    case factionReceived    // 流派確認（個人可見）
    case factionConfirmed   // 玩家確認流派（公開）

    // 卡牌相關
    case cardPlayed         // 出牌
    case cardSkipped        // 跳過出牌
    case cardExecuting      // 正在執行效果
    case cardExecuted       // 效果執行完成

    // 目標相關
    case targetSelected     // 選擇目標
    case factionViewed      // 查看流派牌
    case factionRevealed    // 公開流派牌（全體可見）
    case ninjaCardViewed    // 查看忍者牌

    // 戰鬥相關
    case attackLaunched     // 發動攻擊
    case playerKilled       // 玩家被殺
    case counterUsed        // 使用反制牌
    case attackReflected    // 攻擊被反彈

    // 榮譽標記
    case honorExchanged     // 交換榮譽標記
    case honorStolen        // 偷取榮譽標記
    case honorGained        // 獲得榮譽標記

    // 騙徒特殊
    case factionSwapped         // 交換流派牌（百變者）
    case cardRetrieved          // 從棄牌堆拿取（掘墓人）
    case tricksterPlaceholder   // 騙徒效果開發中

    // 輪抽相關
    case draftKept              // 玩家保留卡牌（僅自己可見）
    case draftPassed            // 傳牌完成（公開但不含卡片內容）
    case draftReceived          // 收到上家傳牌（僅自己可見）
    case playerConnectionChanged // 玩家斷線/重連

    /// 圖標
    var icon: String {
        switch self {
        case .phaseStarted, .phaseEnded:
            return "⏭️"
        case .gameFinished:
            return GameEmoji.trophy
        case .factionReceived, .factionConfirmed:
            return "🎭"
        case .cardPlayed:
            return "🎴"
        case .cardSkipped:
            return "⏩"
        case .cardExecuting, .cardExecuted:
            return "✨"
        case .targetSelected:
            return "🎯"
        case .factionViewed:
            return "🔍"
        case .factionRevealed:
            return "📢"
        case .ninjaCardViewed:
            return "👁️"
        case .attackLaunched:
            return GameEmoji.swords
        case .playerKilled:
            return GameEmoji.skull
        case .counterUsed:
            return "🛡️"
        case .attackReflected:
            return "↩️"
        case .honorExchanged:
            return "🔄"
        case .honorStolen:
            return "🦝"
        case .honorGained:
            return GameEmoji.honorToken
        case .factionSwapped:
            return "🔀"
        case .cardRetrieved:
            return "⚰️"
        case .tricksterPlaceholder:
            return "🛠️"
        case .draftKept:
            return "✋"
        case .draftPassed:
            return "📤"
        case .draftReceived:
            return "📨"
        case .playerConnectionChanged:
            return "📶"
        }
    }
}
