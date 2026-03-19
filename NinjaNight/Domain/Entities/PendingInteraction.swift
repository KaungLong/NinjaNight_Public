//
//  PendingInteraction.swift
//  NinjaNight
//
//  玩家互動請求 / 互動類型 / 互動狀態
//

import Foundation

// MARK: - InteractionRouting

/// 互動路由目標
nonisolated enum InteractionRouting: Sendable {
    case designatedPlayer
    case host
}

// MARK: - InteractionType

nonisolated enum InteractionType: String, Codable, Sendable {
    case confirmReveal
    case exchangeTokens
    case counterAttack
    case reflectorNotify
    case selectCard
    case killDecision

    // 靈魂商販
    case soulTraderChoice
    case soulTraderViewFaction
    case soulTraderViewTokens
    case soulTraderSelectMyToken

    // 掘墓人
    case gravediggerChoice
    case gravediggerAction
    case gravediggerExecute

    // 百變者
    case shapeshifterConfirm

    var routingTarget: InteractionRouting {
        switch self {
        case .gravediggerExecute: return .host
        default: return .designatedPlayer
        }
    }
}

// MARK: - InteractionStatus

nonisolated enum InteractionStatus: String, Codable, Sendable {
    case waiting
    case accepted
    case declined
    case expired
}

// MARK: - PendingInteraction

nonisolated struct PendingInteraction: Codable, Sendable, Equatable {
    let id: String
    let type: InteractionType
    let fromPlayerId: String
    let toPlayerId: String
    var status: InteractionStatus
    let data: [String: String]?
    let createdAt: TimeInterval
    let expiresAt: TimeInterval?

    init(
        id: String = UUID().uuidString,
        type: InteractionType,
        fromPlayerId: String,
        toPlayerId: String,
        status: InteractionStatus = .waiting,
        data: [String: String]? = nil,
        expiresAt: TimeInterval? = nil
    ) {
        self.id = id
        self.type = type
        self.fromPlayerId = fromPlayerId
        self.toPlayerId = toPlayerId
        self.status = status
        self.data = data
        self.createdAt = Date().timeIntervalSince1970
        self.expiresAt = expiresAt
    }
}
