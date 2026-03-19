//
//  AssassinPhaseHandler.swift
//  NinjaNight
//
//  盲眼刺客子階段處理器
//  效果：不看流派牌直接擊殺目標
//

import Foundation

// MARK: - AssassinPhaseHandler

/// 盲眼刺客子階段處理器
/// TODO: 實現反制牌機制（殉道者/還施僧）
nonisolated final class AssassinPhaseHandler: ActionSubPhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var subPhase: ActionSubPhase { .blindAssassin }
    override var supportsCounterCard: Bool { true }  // 支援反制牌
    
    // MARK: - Override Methods
    
    override func executeCard(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        secondTargetId: String? = nil,
        context: PhaseContext
    ) async throws -> ActionResult {
        return try await ActionExecutor().executeAssassin(
            card: card,
            playerId: playerId,
            targetId: targetId,
            context: context
        )
    }
}
