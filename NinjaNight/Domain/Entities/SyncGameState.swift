//
//  SyncGameState.swift
//  NinjaNight
//
//  狀態同步模式的遊戲狀態
//  所有玩家持續觀察此狀態，UI 根據狀態變化自動更新
//
//  相關型別已拆分至獨立檔案：
//    ExecutionQueue.swift       — ExecutionQueueStatus / ExecutionQueueEntry
//    RoundParticipation.swift   — RoundParticipationMode / RoundParticipationState
//    PublicPlayerData.swift     — PublicPlayerData / MartyrTokenAward
//    RevealedInfo.swift         — RevealedInfo / EffectAnnouncement / CurrentExecution
//    PendingInteraction.swift   — PendingInteraction / InteractionType / InteractionStatus
//    GameProgress.swift         — GameProgress
//    PlayerPrivateData.swift    — PlayerPrivateData / PlayerFaction
//    GameSubmission.swift       — GameSubmission / SubmissionData / SubmissionType
//

import Foundation

// MARK: - SyncGameState

/// 同步用遊戲狀態
/// Host 更新，所有玩家觀察
nonisolated struct SyncGameState: Codable, Sendable, Equatable {
    var phase: GamePhase
    var subPhase: ActionSubPhase?
    var step: ActionStep?
    var round: Int

    var currentExecution: CurrentExecution?
    var revealedInfo: RevealedInfo?
    var pendingInteraction: PendingInteraction?
    var roundResult: RoundResult?
    var finalWinners: [String]?
    var drawnTokens: [String: HonorToken]?
    var showVictoryCheck: Bool?
    var martyrTokenAward: MartyrTokenAward?
    var roundParticipation: [String: RoundParticipationState]?
    var effectAnnouncement: EffectAnnouncement?
    var timestamp: TimeInterval

    init(
        phase: GamePhase = .waiting,
        subPhase: ActionSubPhase? = nil,
        step: ActionStep? = nil,
        round: Int = 0,
        currentExecution: CurrentExecution? = nil,
        revealedInfo: RevealedInfo? = nil,
        pendingInteraction: PendingInteraction? = nil,
        roundResult: RoundResult? = nil,
        finalWinners: [String]? = nil,
        drawnTokens: [String: HonorToken]? = nil,
        showVictoryCheck: Bool? = nil,
        martyrTokenAward: MartyrTokenAward? = nil,
        roundParticipation: [String: RoundParticipationState]? = nil,
        effectAnnouncement: EffectAnnouncement? = nil,
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.phase = phase
        self.subPhase = subPhase
        self.step = step
        self.round = round
        self.currentExecution = currentExecution
        self.revealedInfo = revealedInfo
        self.pendingInteraction = pendingInteraction
        self.roundResult = roundResult
        self.finalWinners = finalWinners
        self.drawnTokens = drawnTokens
        self.showVictoryCheck = showVictoryCheck
        self.martyrTokenAward = martyrTokenAward
        self.roundParticipation = roundParticipation
        self.effectAnnouncement = effectAnnouncement
        self.timestamp = timestamp
    }

    // MARK: - Factory Methods

    static func action(
        subPhase: ActionSubPhase? = nil,
        step: ActionStep? = nil,
        round: Int,
        currentExecution: CurrentExecution? = nil,
        revealedInfo: RevealedInfo? = nil,
        pendingInteraction: PendingInteraction? = nil
    ) -> SyncGameState {
        SyncGameState(
            phase: .action, subPhase: subPhase, step: step, round: round,
            currentExecution: currentExecution, revealedInfo: revealedInfo,
            pendingInteraction: pendingInteraction
        )
    }

    static func drafting(step: ActionStep? = nil, round: Int) -> SyncGameState {
        SyncGameState(phase: .drafting, step: step, round: round)
    }

    static func roundIntro(round: Int) -> SyncGameState {
        SyncGameState(phase: .roundIntro, round: round)
    }

    static func factionReveal(round: Int) -> SyncGameState {
        SyncGameState(phase: .factionReveal, round: round)
    }

    static func reveal(round: Int) -> SyncGameState {
        SyncGameState(phase: .reveal, round: round)
    }

    static func scoring(round: Int) -> SyncGameState {
        SyncGameState(phase: .scoring, round: round)
    }

    static func finished(winners: [String], round: Int = 0) -> SyncGameState {
        SyncGameState(phase: .finished, round: round, finalWinners: winners)
    }
}

// MARK: - SyncGameState Helpers

nonisolated extension SyncGameState {
    func participationState(for playerId: String) -> RoundParticipationState {
        roundParticipation?[playerId] ?? RoundParticipationState(mode: .active, isolationRoundsRemaining: 0)
    }
}
