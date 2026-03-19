//
//  ExecutionQueue.swift
//  NinjaNight
//
//  執行佇列相關型別
//

import Foundation

// MARK: - ExecutionQueueStatus

nonisolated enum ExecutionQueueStatus: String, Codable, Sendable, Equatable {
    case queued
    case selectingTarget
    case executing
    case interacting
    case awaitingConfirmation
    case completed
    case skipped

    var displayText: String {
        switch self {
        case .queued: return "待執行"
        case .selectingTarget: return "選目標中"
        case .executing: return "NOW"
        case .interacting: return "互動中"
        case .awaitingConfirmation: return "待確認"
        case .completed: return "已完成"
        case .skipped: return "已跳過"
        }
    }
}

// MARK: - ExecutionQueueEntry

/// 執行佇列持久化條目（用於斷線恢復）
nonisolated struct ExecutionQueueEntry: Codable, Sendable, Equatable {
    let playerId: String
    let cardId: String      // UUID string
    let cardType: String    // NinjaCardType.rawValue
    let cardNumber: Int
    var status: ExecutionQueueStatus = .queued
    var targetIds: [String]? = nil
    var targetNames: [String]? = nil
    var note: String? = nil

    init(
        playerId: String,
        cardId: String,
        cardType: String,
        cardNumber: Int,
        status: ExecutionQueueStatus = .queued,
        targetIds: [String]? = nil,
        targetNames: [String]? = nil,
        note: String? = nil
    ) {
        self.playerId = playerId
        self.cardId = cardId
        self.cardType = cardType
        self.cardNumber = cardNumber
        self.status = status
        self.targetIds = targetIds
        self.targetNames = targetNames
        self.note = note
    }

    enum CodingKeys: String, CodingKey {
        case playerId, cardId, cardType, cardNumber, status, targetIds, targetNames, note
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        playerId = try container.decode(String.self, forKey: .playerId)
        cardId = try container.decode(String.self, forKey: .cardId)
        cardType = try container.decode(String.self, forKey: .cardType)
        cardNumber = try container.decode(Int.self, forKey: .cardNumber)
        status = try container.decodeIfPresent(ExecutionQueueStatus.self, forKey: .status) ?? .queued
        targetIds = try container.decodeIfPresent([String].self, forKey: .targetIds)
        targetNames = try container.decodeIfPresent([String].self, forKey: .targetNames)
        note = try container.decodeIfPresent(String.self, forKey: .note)
    }
}
