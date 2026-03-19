//
//  SpyPhaseHandler.swift
//  NinjaNight
//
//  密探子階段處理器
//  效果：查看一名玩家的流派牌
//

import Foundation

// MARK: - SpyPhaseHandler

/// 密探子階段處理器
nonisolated final class SpyPhaseHandler: ActionSubPhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var subPhase: ActionSubPhase { .spy }
    
    // MARK: - Override Methods
    
    override func executeCard(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        secondTargetId: String? = nil,
        context: PhaseContext
    ) async throws -> ActionResult {
        return try await ActionExecutor().executeSpy(
            card: card,
            playerId: playerId,
            targetId: targetId,
            context: context
        )
    }
}
