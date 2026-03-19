//
//  RevealPhaseHandler.swift
//  NinjaNight
//
//  揭示階段處理器
//  揭示所有玩家的流派牌，並自動進入結算階段
//

import Foundation

// MARK: - RevealPhaseHandler

/// 揭示階段處理器
/// 自動顯示所有玩家的流派牌（包含死亡玩家）
nonisolated final class RevealPhaseHandler: BasePhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var phaseType: GamePhase { .reveal }
    
    // MARK: - Override Methods
    
    /// 揭示階段需要所有玩家確認（讓玩家有時間查看結果）
    override func getRequiredPlayers(allPlayers: [Player]) -> [String] {
        return allPlayers.map { $0.id }
    }
    
    override func onPhaseStart(context: PhaseContext) async throws {
        DomainLog.gameImportant("📍 Reveal phase started - showing all factions")
        
        // 僅揭示本回合參與玩家的陣營到 PublicPlayerData
        try await context.syncService.revealFactions(for: context.playerIds)
        
        DomainLog.gameImportant("✅ All factions revealed")
        
        // 重要：寫入階段的 progress 給 Firebase，這樣才能觸發 Mock 玩家自動提交
        let progress = GameProgress.requiring(context.playerIds)
        try await context.syncService.updateProgress(progress)
        DomainLog.gameImportant("📊 Reveal phase progress initialized: \(context.playerIds.count) players need to confirm")
    }

    override func createNextPhaseProgress(context: PhaseContext) -> GameProgress {
        return .requiring(context.playerIds)
    }
    
    override func handleSubmission(playerId: String, submission: GameSubmission, context: PhaseContext) async throws -> Bool {
        return handleConfirmationSubmission(playerId: playerId, submission: submission, phaseName: "reveal")
    }
    
    /// 階段結束邏輯：自動進入結算階段
    override func performPhaseEndLogic(context: PhaseContext) async throws -> SyncGameState? {
        DomainLog.gameImportant("📍 Reveal phase complete, entering scoring phase")
        
        // 重要：保留在 reveal 開始時寫入的 roundResult、drawnTokens、finalWinners
        var scoringState = SyncGameState.scoring(round: context.round)
        
        // 從當前 state 複製結算結果（這些在上忍結束時已計算並寫入）
        if let currentState = await context.syncService.currentState {
            scoringState.roundResult = currentState.roundResult
            scoringState.drawnTokens = currentState.drawnTokens
            scoringState.finalWinners = currentState.finalWinners
            DomainLog.gameImportant("📋 Preserved roundResult: \(currentState.roundResult?.winnerDisplayText ?? "nil")")
        } else {
            DomainLog.error("❌ Cannot preserve roundResult - currentState is nil")
        }
        
        return scoringState
    }
    
    override func autoSubmitForMockPlayer(playerId: String, context: PhaseContext) async throws {
        try await autoSubmitConfirmation(for: playerId, context: context, phaseName: "reveal")
    }
}
