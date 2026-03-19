//
//  PlayerAction.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - PlayerAction

/// 玩家行動記錄
/// 儲存在 Realtime Database /games/{gameId}/actions/{round}/{subPhase}/{actionId}
nonisolated struct PlayerAction: Identifiable, Codable, Sendable, Equatable {
    let id: UUID
    let playerId: String
    let cardType: NinjaCardType
    let targetId: String?
    let secondTargetId: String?  // 騙徒百變者需要兩個目標
    let subPhase: ActionSubPhase
    let timestamp: Date
    let tricksterNumber: Int?    // 騙徒牌的編號（1-6）
    var result: ActionResult?
    
    // MARK: - Initialization
    
    init(
        id: UUID = UUID(),
        playerId: String,
        cardType: NinjaCardType,
        targetId: String? = nil,
        secondTargetId: String? = nil,
        subPhase: ActionSubPhase,
        timestamp: Date = Date(),
        tricksterNumber: Int? = nil,
        result: ActionResult? = nil
    ) {
        self.id = id
        self.playerId = playerId
        self.cardType = cardType
        self.targetId = targetId
        self.secondTargetId = secondTargetId
        self.subPhase = subPhase
        self.timestamp = timestamp
        self.tricksterNumber = tricksterNumber
        self.result = result
    }
}

// MARK: - ActionResult

/// 行動結果
nonisolated struct ActionResult: Codable, Sendable, Equatable {
    let success: Bool
    var description: String
    var revealedInfo: ActionRevealedInfo?
    var killResult: KillResult?
    var tricksterEffect: TricksterEffect?
    var isPlaceholder: Bool = false  // 效果開發中 placeholder
    var awaitingKillDecision: Bool = false  // 上忍專用：等待擊殺決策
    var pendingInteraction: PendingInteraction? = nil // 等待互動（反制牌等）
}

// MARK: - ActionRevealedInfo

/// 揭示的資訊（密探、隱士、上忍使用）- 行動用舊格式
nonisolated struct ActionRevealedInfo: Codable, Sendable, Equatable {
    let targetId: String
    var factionCard: FactionCard?
    var ninjaCard: NinjaCard?  // 隱士額外揭示
}

// MARK: - KillResult

/// 擊殺結果
nonisolated struct KillResult: Codable, Sendable, Equatable {
    let targetId: String
    let success: Bool
    let wasCountered: Bool       // 是否被反制
    let counterPlayerId: String? // 反制者 ID
    let counterType: CounterType? // 反制類型（殉道者/還施僧）
    let attackerKilled: Bool     // 攻擊者是否被反殺（還施僧效果）

    init(
        targetId: String,
        success: Bool,
        wasCountered: Bool = false,
        counterPlayerId: String? = nil,
        counterType: CounterType? = nil,
        attackerKilled: Bool = false
    ) {
        self.targetId = targetId
        self.success = success
        self.wasCountered = wasCountered
        self.counterPlayerId = counterPlayerId
        self.counterType = counterType
        self.attackerKilled = attackerKilled
    }
}

// MARK: - TricksterEffect

/// 騙徒效果（對應騙徒牌編號 1-6）
nonisolated enum TricksterEffect: Int, Codable, Sendable, CaseIterable {
    case shapeshifter = 1  // 百變者
    case gravedigger = 2   // 掘墓人
    case troublemaker = 3  // 搗蛋鬼
    case soulTrader = 4    // 靈魂商販
    case thief = 5         // 竊賊
    case judge = 6         // 裁判

    /// 顯示名稱
    var displayName: String {
        switch self {
        case .shapeshifter: return "百變者"
        case .gravedigger: return "掘墓人"
        case .troublemaker: return "搗蛋鬼"
        case .soulTrader: return "靈魂商販"
        case .thief: return "竊賊"
        case .judge: return "裁判"
        }
    }

    /// 效果描述（固定文字；UI 層如需動態覆寫請使用 AppConfigStore）
    var description: String { defaultDescription }

    /// 簡短描述（固定文字；UI 層如需動態覆寫請使用 AppConfigStore）
    var shortDescription: String { defaultShortDescription }

    /// 效果對應的 Emoji
    var emoji: String {
        switch self {
        case .shapeshifter: return "🔄"   // 交換
        case .gravedigger: return "⚰️"    // 墳墓
        case .troublemaker: return "😈"   // 搗蛋
        case .soulTrader: return "💫"     // 靈魂
        case .thief: return "🦝"          // 小偷
        case .judge: return GameEmoji.tie // 裁判
        }
    }

    /// 是否需要選擇目標
    var requiresTarget: Bool {
        switch self {
        case .shapeshifter: return true   // 需要選擇兩位玩家
        case .gravedigger: return false   // 從棄牌堆選擇
        case .troublemaker: return true   // 需要選擇一位玩家
        case .soulTrader: return true     // 需要選擇一位玩家
        case .thief: return true          // 需要選擇榮譽標記比自己多的玩家
        case .judge: return true          // 需要選擇擊殺目標
        }
    }

    /// 需要選擇的目標數量
    var targetCount: Int {
        switch self {
        case .shapeshifter: return 2  // 兩位玩家
        default: return 1
        }
    }

    /// 是否會揭示自己的流派牌
    var revealsOwnFaction: Bool {
        switch self {
        case .thief, .judge: return true
        default: return false
        }
    }

    /// 是否為擊殺效果
    var isKillEffect: Bool {
        self == .judge
    }

    /// 是否可被反制
    var canBeCountered: Bool {
        // 裁判的擊殺效果不受反制牌影響
        return !isKillEffect
    }

    /// 預設騙徒效果完整描述（作為本地 fallback 與遠端設定 seed）
    static var defaultDescriptionsByRawValue: [String: String] {
        var result: [String: String] = [:]
        for effect in Self.allCases {
            result[String(effect.rawValue)] = effect.defaultDescription
        }
        return result
    }

    /// 預設騙徒效果簡短描述（作為本地 fallback 與遠端設定 seed）
    static var defaultShortDescriptionsByRawValue: [String: String] {
        var result: [String: String] = [:]
        for effect in Self.allCases {
            result[String(effect.rawValue)] = effect.defaultShortDescription
        }
        return result
    }

    private var defaultDescription: String {
        switch self {
        case .shapeshifter:
            return "查看兩位玩家的流派牌後，你可以選擇交換該牌。兩位玩家在收到流派牌後不可以查看"
        case .gravedigger:
            return "查看兩張棄牌堆的忍者牌，並拿取其中 1 張。你可以選擇立刻使用或之後使用"
        case .troublemaker:
            return "查看一位玩家的流派牌後，你可以選擇是否揭示給所有人知道"
        case .soulTrader:
            return "查看一位玩家的所有榮譽標記或流派牌，之後你可以選擇與該玩家交換一個榮譽標記"
        case .thief:
            return "揭示你的流派牌，你可以從榮譽標記比你多的玩家那裡拿取一個榮譽標記"
        case .judge:
            return "揭示你的流派牌，並擊殺一位玩家。此牌效果不受反制牌影響"
        }
    }

    private var defaultShortDescription: String {
        switch self {
        case .shapeshifter: return "交換兩人流派牌"
        case .gravedigger: return "從棄牌堆拿牌"
        case .troublemaker: return "可公開他人身份"
        case .soulTrader: return "交換榮譽標記"
        case .thief: return "偷取榮譽標記"
        case .judge: return "無視反制擊殺"
        }
    }
}

// MARK: - CounterType

/// 反制類型
nonisolated enum CounterType: String, Codable, Sendable {
    case martyr     // 殉道者：獲得榮譽標記但仍死亡
    case reflector  // 還施僧：避免死亡並反殺

    /// 顯示名稱
    var displayName: String {
        switch self {
        case .martyr: return "殉道者"
        case .reflector: return "還施僧"
        }
    }

    /// 效果描述
    var description: String {
        switch self {
        case .martyr:
            return "獲得一個榮譽標記，但仍會死亡"
        case .reflector:
            return "避免死亡，並反殺攻擊者"
        }
    }
}

// MARK: - CounterCardResponse

/// 反制牌回應類型
nonisolated enum CounterCardResponse: String, Codable, Sendable {
    case usedMartyr    // 使用殉道者
    case usedReflector // 使用還施僧
    case declined      // 選擇不使用
    case timeout       // 超時未回應

    /// 轉換為 CounterType（如果有使用反制牌）
    var counterType: CounterType? {
        switch self {
        case .usedMartyr: return .martyr
        case .usedReflector: return .reflector
        case .declined, .timeout: return nil
        }
    }

    /// 是否使用了反制牌
    var didUseCounter: Bool {
        self == .usedMartyr || self == .usedReflector
    }
}

// MARK: - PlayerAction Extensions

nonisolated extension PlayerAction {
    /// 是否為攻擊行動
    var isAttackAction: Bool {
        cardType == .blindAssassin || cardType == .jonin
    }
    
    /// 是否為情報收集行動
    var isIntelAction: Bool {
        cardType == .spy || cardType == .hermit || cardType == .jonin
    }
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension PlayerAction {
    static func mock(
        playerId: String = "player_1",
        cardType: NinjaCardType = .spy,
        targetId: String? = "player_2",
        subPhase: ActionSubPhase = .spy
    ) -> PlayerAction {
        PlayerAction(
            playerId: playerId,
            cardType: cardType,
            targetId: targetId,
            subPhase: subPhase,
            result: ActionResult(
                success: true,
                description: "成功執行 \(cardType.displayName)"
            )
        )
    }
}
#endif
