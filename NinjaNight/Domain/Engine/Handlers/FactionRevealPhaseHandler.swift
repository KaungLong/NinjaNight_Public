//
//  FactionRevealPhaseHandler.swift
//  NinjaNight
//
//  流派確認階段處理器
//  玩家看到流派後點擊確認，全部確認後進入輪抽階段
//

import Foundation

// MARK: - FactionRevealPhaseHandler

/// 流派確認階段處理器
/// 繼承自 BasePhaseHandler，自動執行階段轉換時的清理邏輯
nonisolated final class FactionRevealPhaseHandler: BasePhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var phaseType: GamePhase { .factionReveal }
    
    // MARK: - Override Methods
    
    override func onPhaseStart(context: PhaseContext) async throws {
        // 流派確認階段開始時，記錄各玩家的流派分配 Log
        // （從 RoundIntroPhaseHandler 移至此處，避免在流派揭示前洩漏資訊）
        if await context.syncService.isHost {
            for player in context.roundParticipants {
                if let factionCard = player.factionCard {
                    let logEntry = GameLogEntry.factionReceived(
                        playerId: player.id,
                        playerName: player.displayName,
                        faction: factionCard.asPlayerFaction
                    )
                    try await context.syncService.appendLog(logEntry)
                }
            }
            // 明確重置為本回合參與名單，避免沿用上一階段 required roster
            try await context.syncService.updateProgress(.requiring(context.playerIds))
        }
        DomainLog.game("📍 FactionReveal phase started, faction logs created")
    }
    
    override func handleSubmission(playerId: String, submission: GameSubmission, context: PhaseContext) async throws -> Bool {
        // 確認類型的提交直接處理，使用預設的進度更新
        guard case .confirm(let confirmed) = submission.data else {
            DomainLog.error("❌ Invalid submission type for factionReveal: \(submission.type)")
            return false
        }
        
        DomainLog.game("✅ Player \(playerId) confirmed faction: \(confirmed)")
        return true  // 使用預設的進度更新邏輯
    }
    
    /// 階段結束邏輯（BasePhaseHandler 會自動清除 submissions 和重置 progress）
    override func performPhaseEndLogic(context: PhaseContext) async throws -> SyncGameState? {
        DomainLog.gameImportant("📍 Faction reveal complete, entering drafting phase")
        // 返回下一階段狀態
        return SyncGameState.drafting(step: .draft1, round: context.round)
    }
    
    override func autoSubmitForMockPlayer(playerId: String, context: PhaseContext) async throws {
        // Mock 玩家自動確認流派
        let submission = GameSubmission(
            playerId: playerId,
            type: .confirmation,
            data: .confirm(confirmed: true)
        )
        
        // 使用 submitActionForPlayer 以正確的 playerId 寫入 Firebase
        try await context.syncService.submitActionForPlayer(playerId, submission: submission)
        DomainLog.gameImportant("🤖 Mock player \(playerId) auto-confirmed faction")
    }
}
