//
//  RoundParticipation.swift
//  NinjaNight
//
//  玩家回合參與狀態（斷線接管 / 隔離 / 觀戰）
//

import Foundation

// MARK: - RoundParticipationMode

nonisolated enum RoundParticipationMode: String, Codable, Sendable, Equatable {
    case active
    case mockControlled
    case isolatedThisRound
    case spectating
    case rejoinNextRound
}

// MARK: - RoundParticipationState

nonisolated struct RoundParticipationState: Codable, Sendable, Equatable {
    var mode: RoundParticipationMode
    var isolationRoundsRemaining: Int

    init(mode: RoundParticipationMode = .active, isolationRoundsRemaining: Int = 0) {
        self.mode = mode
        self.isolationRoundsRemaining = max(0, isolationRoundsRemaining)
    }
}
