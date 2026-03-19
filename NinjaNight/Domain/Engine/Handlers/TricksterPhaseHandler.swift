//
//  TricksterPhaseHandler.swift
//  NinjaNight
//
//  騙徒子階段處理器
//  效果：根據騙徒卡編號執行不同效果
//

import Foundation

// MARK: - TricksterPhaseHandler

/// 騙徒子階段處理器
nonisolated final class TricksterPhaseHandler: ActionSubPhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var subPhase: ActionSubPhase { .trickster }
    
    override func getTargetRequirement(for card: NinjaCard?) -> TargetRequirement {
        guard let card = card, let effect = TricksterEffect(rawValue: card.number) else {
            return .single
        }
        
        if !effect.requiresTarget {
            return .none
        }
        
        switch effect.targetCount {
        case 2: return .dual
        default: return .single
        }
    }
    
    // MARK: - Override Methods
    
    override func executeCard(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        secondTargetId: String? = nil,
        context: PhaseContext
    ) async throws -> ActionResult {
        return try await ActionExecutor().executeTrickster(
            card: card,
            playerId: playerId,
            targetId: targetId,
            secondTargetId: secondTargetId,
            context: context
        )
    }
}
