//
//  DraftingPhaseHandler.swift
//  NinjaNight
//
//  輪抽階段處理器
//  處理輪抽第一輪和第二輪的邏輯
//  注意：輪抽的傳牌邏輯由 GameViewModel 處理，此 Handler 只負責驗證提交
//

import Foundation

// MARK: - DraftingPhaseHandler

/// 輪抽階段處理器
/// 繼承自 BasePhaseHandler，但輪抽邏輯由 GameViewModel 處理
///
/// 注意：此 Handler 的 `performPhaseEndLogic` 返回 nil，
/// 讓 GameViewModel 的 `processDraftRound1Completion` / `processDraftRound2Completion` 處理傳牌邏輯
nonisolated final class DraftingPhaseHandler: BasePhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var phaseType: GamePhase { .drafting }
    
    // MARK: - Override Methods
    
    override func onPhaseStart(context: PhaseContext) async throws {
        DomainLog.gameImportant("📍 Drafting phase started (round \(context.round))")
        
        // 如果 hostSkipsDraft 開啟，自動為房主提交選擇
        // 這讓房主可以保留所有預分配的卡牌（用於測試）
        if GameSetupHelper.hostSkipsDraft,
           let hostId = context.roundParticipants.first?.id {
            DomainLog.gameImportant("🎯 [Debug] Host skip draft enabled - auto-submitting for host")
            
            // 第一輪選 index 0，第二輪選 index 0
            // 這會保留預分配的前兩張牌（殉道者 + 還施僧）
            let keptIndex = 0  // 總是選第一張
            
            let draftData = SubmissionData.DraftData(
                round: context.round,
                keptCardIndex: keptIndex,
                keptCard: .init(type: "debug", number: 0)
            )
            
            let submission = GameSubmission(
                playerId: hostId,
                type: .draftSelection,
                data: .draft(draftData)
            )
            
            try await context.syncService.submitActionForPlayer(hostId, submission: submission)
            DomainLog.gameImportant("🎯 [Debug] Host auto-submitted draft selection (index \(keptIndex))")
        }
    }
    
    override func handleSubmission(playerId: String, submission: GameSubmission, context: PhaseContext) async throws -> Bool {
        // 確認是輪抽選擇類型的提交
        guard case .draft(let draftData) = submission.data else {
            DomainLog.error("❌ Invalid submission type for drafting: \(submission.type)")
            return false
        }
        
        DomainLog.gameImportant("✅ Player \(playerId) selected card index \(draftData.keptCardIndex) in round \(draftData.round)")
        return true  // 使用預設的進度更新邏輯
    }
    
    /// 輪抽邏輯在 GameViewModel 的 processDraftRound1Completion / processDraftRound2Completion 處理
    /// 返回 nil 讓 GameViewModel 使用 switch case 邏輯
    ///
    /// 注意：由於返回 nil，BasePhaseHandler.onPhaseEnd 不會清除 submissions 和重置 progress
    /// 這些操作由 GameViewModel 的 processDraftRoundXCompletion 方法處理
    override func performPhaseEndLogic(context: PhaseContext) async throws -> SyncGameState? {
        DomainLog.gameImportant("📍 Drafting round \(context.round) complete")
        return nil  // 返回 nil 讓 GameViewModel 處理
    }
    
    override func autoSubmitForMockPlayer(playerId: String, context: PhaseContext) async throws {
        // Mock 玩家隨機選擇一張牌（預設選第一張）
        let keptCardIndex = 0
        
        let draftData = SubmissionData.DraftData(
            round: context.round,
            keptCardIndex: keptCardIndex,
            keptCard: .init(type: "hermit", number: 1)  // 佔位符，實際牌由 Host 處理
        )
        
        let submission = GameSubmission(
            playerId: playerId,
            type: .draftSelection,
            data: .draft(draftData)
        )
        
        // 使用 submitActionForPlayer 以正確的 playerId 寫入 Firebase
        try await context.syncService.submitActionForPlayer(playerId, submission: submission)
        DomainLog.gameImportant("🤖 Mock player \(playerId) auto-selected card index \(keptCardIndex)")
    }
}
