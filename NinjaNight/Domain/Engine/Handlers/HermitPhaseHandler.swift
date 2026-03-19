//
//  HermitPhaseHandler.swift
//  NinjaNight
//
//  隱士子階段處理器
//  效果：查看一名玩家的流派牌和一張隨機的忍者牌
//

import Foundation

// MARK: - HermitPhaseHandler

/// 隱士子階段處理器
nonisolated final class HermitPhaseHandler: ActionSubPhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var subPhase: ActionSubPhase { .hermit }
    
    // MARK: - Override Methods
    
    override func executeCard(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        secondTargetId: String? = nil,
        context: PhaseContext
    ) async throws -> ActionResult {
        return try await ActionExecutor().executeHermit(
            card: card,
            playerId: playerId,
            targetId: targetId,
            context: context
        )
    }
}
