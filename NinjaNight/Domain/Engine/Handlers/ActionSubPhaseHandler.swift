//
//  ActionSubPhaseHandler.swift
//  NinjaNight
//
//  行動子階段處理器基礎類別
//  所有 Spy/Hermit/Trickster/Assassin/Jonin Handler 繼承此類
//
//  Reaction handlers 拆分至：
//    ActionSubPhaseHandler+CounterAttack.swift
//    ActionSubPhaseHandler+TricksterReactions.swift
//    ActionSubPhaseHandler+Gravedigger.swift
//    ActionSubPhaseHandler+Shapeshifter.swift
//

import Foundation

// MARK: - TargetRequirement

/// 目標需求類型
nonisolated enum TargetRequirement: Sendable {
    case none
    case single
    case dual
    case selfTarget
}

// MARK: - ActionSubPhaseHandler

/// 行動子階段處理器基礎類別
nonisolated class ActionSubPhaseHandler: BasePhaseHandler, @unchecked Sendable {

    // MARK: - Abstract Properties (子類必須覆寫)

    var subPhase: ActionSubPhase {
        fatalError("Subclass must override subPhase")
    }

    var cardType: NinjaCardType {
        subPhase.cardType
    }

    func getTargetRequirement(for card: NinjaCard?) -> TargetRequirement {
        return .single
    }

    var requiresTarget: Bool { getTargetRequirement(for: nil) != .none }
    var supportsCounterCard: Bool { false }

    // MARK: - Final Implementation

    final override var phaseType: GamePhase { .action }

    // MARK: - Template Methods (子類實現)

    func executeCard(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        secondTargetId: String? = nil,
        context: PhaseContext
    ) async throws -> ActionResult {
        fatalError("Subclass must override executeCard")
    }

    // MARK: - BasePhaseHandler Overrides

    override func onPhaseStart(context: PhaseContext) async throws {
        DomainLog.gameImportant("📍 \(subPhase.displayName) started")
    }

    override func handleSubmission(
        playerId: String,
        submission: GameSubmission,
        context: PhaseContext
    ) async throws -> Bool {
        switch submission.type {
        case .cardSelection:
            DomainLog.gameImportant("✅ Player \(playerId) submitted card selection for \(subPhase)")
            return true
        case .targetSelection:
            DomainLog.gameImportant("✅ Player \(playerId) selected target for \(subPhase)")
            return true
        case .confirmation:
            DomainLog.gameImportant("✅ Player \(playerId) confirmed reveal for \(subPhase)")
            return true
        case .reaction:
            return try await handleReaction(playerId: playerId, submission: submission, context: context)
        default:
            DomainLog.error("❌ Invalid submission type for \(subPhase): \(submission.type)")
            return false
        }
    }

    override func performPhaseEndLogic(context: PhaseContext) async throws -> SyncGameState? {
        DomainLog.gameImportant("📍 \(subPhase.displayName) complete")
        return nil
    }

    override func autoSubmitForMockPlayer(playerId: String, context: PhaseContext) async throws {
        let submission = GameSubmission(
            playerId: playerId,
            type: .cardSelection,
            data: .cardSelection(SubmissionData.CardSelectionData(cards: [], skipped: true))
        )
        try await context.syncService.submitActionForPlayer(playerId, submission: submission)
        DomainLog.gameImportant("🤖 Mock \(playerId) skipped \(subPhase.displayName)")
    }

    // MARK: - Reaction Dispatcher

    private func handleReaction(
        playerId: String,
        submission: GameSubmission,
        context: PhaseContext
    ) async throws -> Bool {
        guard case .reaction(let reactionData) = submission.data else { return false }

        DomainLog.gameImportant("🛡️ Processing reaction from \(playerId): \(reactionData.accept ? "Accepted" : "Declined")")

        if let pending = await context.syncService.currentState?.pendingInteraction,
           pending.type == .confirmReveal,
           pending.fromPlayerId == playerId {
            return try await handleConfirmRevealReaction(
                playerId: playerId, reactionData: reactionData,
                pendingInteraction: pending, context: context
            )
        }

        if let pending = await context.syncService.currentState?.pendingInteraction,
           pending.fromPlayerId == playerId {
            switch pending.type {
            case .soulTraderChoice:
                return try await handleSoulTraderChoiceReaction(
                    playerId: playerId, reactionData: reactionData,
                    pendingInteraction: pending, context: context
                )
            case .soulTraderViewFaction, .soulTraderViewTokens:
                return try await handleSoulTraderViewReaction(
                    playerId: playerId, reactionData: reactionData,
                    pendingInteraction: pending, context: context
                )
            case .soulTraderSelectMyToken:
                return try await handleSoulTraderExchangeReaction(
                    playerId: playerId, reactionData: reactionData,
                    pendingInteraction: pending, context: context
                )
            case .gravediggerChoice:
                return try await handleGravediggerChoiceReaction(
                    playerId: playerId, reactionData: reactionData,
                    pendingInteraction: pending, context: context
                )
            case .gravediggerAction:
                return try await handleGravediggerActionReaction(
                    playerId: playerId, reactionData: reactionData,
                    pendingInteraction: pending, context: context
                )
            case .shapeshifterConfirm:
                return try await handleShapeshifterConfirmReaction(
                    playerId: playerId, reactionData: reactionData,
                    pendingInteraction: pending, context: context
                )
            default:
                break
            }
        }

        return try await handleCounterAttackReaction(
            playerId: playerId, reactionData: reactionData, context: context
        )
    }

    // MARK: - Shared Helpers (used by extension files)

    /// 統一的互動完成收尾：清除互動 + 清除提交 + 標記完成
    func completeInteraction(playerId: String, context: PhaseContext) async throws {
        try await context.syncService.clearPendingInteraction()
        try await context.syncService.clearSubmission(playerId)
        try await context.syncService.updateProgress(.alreadyCompleted(playerId))
    }

    /// Name lookup helper
    func playerName(_ id: String, context: PhaseContext) -> String {
        context.allPlayers.first { $0.id == id }?.displayName ?? "Unknown"
    }
}
