//
//  SubmissionEnvelope.swift
//  NinjaNight
//
//  離線提交佇列（Outbox）封裝
//

import Foundation

/// 提交時的狀態指紋，用於重連後 stale submission 防護
nonisolated struct SubmissionStateFingerprint: Codable, Sendable, Equatable {
    let phase: String?
    let subPhase: Int?
    let step: String?
    let round: Int?
    let currentExecutionPlayerId: String?
    let currentExecutionCardType: String?
    let currentExecutionCardNumber: Int?

    static func from(state: SyncGameState?) -> SubmissionStateFingerprint {
        guard let state else {
            return SubmissionStateFingerprint(
                phase: nil,
                subPhase: nil,
                step: nil,
                round: nil,
                currentExecutionPlayerId: nil,
                currentExecutionCardType: nil,
                currentExecutionCardNumber: nil
            )
        }

        return SubmissionStateFingerprint(
            phase: state.phase.rawValue,
            subPhase: state.subPhase?.rawValue,
            step: state.step?.rawValue,
            round: state.round,
            currentExecutionPlayerId: state.currentExecution?.playerId,
            currentExecutionCardType: state.currentExecution?.cardType,
            currentExecutionCardNumber: state.currentExecution?.cardNumber
        )
    }

    /// 若 envelope 的指紋欄位為 nil，視為「不限制」。
    func isCompatible(with current: SubmissionStateFingerprint) -> Bool {
        if let phase, phase != current.phase { return false }
        if let subPhase, subPhase != current.subPhase { return false }
        if let step, step != current.step { return false }
        if let round, round != current.round { return false }
        if let currentExecutionPlayerId, currentExecutionPlayerId != current.currentExecutionPlayerId { return false }
        if let currentExecutionCardType, currentExecutionCardType != current.currentExecutionCardType { return false }
        if let currentExecutionCardNumber, currentExecutionCardNumber != current.currentExecutionCardNumber { return false }
        return true
    }
}

/// Outbox 單筆封裝
nonisolated struct SubmissionEnvelope: Codable, Sendable, Equatable, Identifiable {
    let id: String
    let submission: GameSubmission
    let stateFingerprint: SubmissionStateFingerprint
    let createdAt: TimeInterval
    var retryCount: Int
    var lastAttemptAt: TimeInterval?

    init(
        id: String = UUID().uuidString,
        submission: GameSubmission,
        stateFingerprint: SubmissionStateFingerprint,
        createdAt: TimeInterval = Date().timeIntervalSince1970,
        retryCount: Int = 0,
        lastAttemptAt: TimeInterval? = nil
    ) {
        self.id = id
        self.submission = submission
        self.stateFingerprint = stateFingerprint
        self.createdAt = createdAt
        self.retryCount = retryCount
        self.lastAttemptAt = lastAttemptAt
    }

    mutating func markAttempt(now: TimeInterval = Date().timeIntervalSince1970) {
        retryCount += 1
        lastAttemptAt = now
    }
}
