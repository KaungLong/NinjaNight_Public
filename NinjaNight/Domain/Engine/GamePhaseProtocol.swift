//
//  GamePhaseProtocol.swift
//  NinjaNight
//
//  階段生命週期協議
//  定義所有遊戲階段的統一行為規範
//

import Foundation

// MARK: - PhaseContext

/// 階段上下文，提供階段處理所需的所有資源
nonisolated struct PhaseContext {
    let syncService: any GamePhaseRuntime
    let allPlayers: [Player]
    let roundParticipantIds: [String]
    let round: Int
    let subPhase: ActionSubPhase?
    var currentExecution: CurrentExecution? = nil
    var roundIntroCountdown: Int = 7
    
    /// 本回合參與玩家（便捷屬性）
    var roundParticipants: [Player] {
        let idSet = Set(roundParticipantIds)
        return allPlayers.filter { idSet.contains($0.id) }
    }

    /// 參與玩家 ID 列表（便捷屬性）
    var playerIds: [String] {
        roundParticipantIds
    }

    /// 所有玩家 ID（包含觀戰/隔離）
    var allPlayerIds: [String] {
        allPlayers.map { $0.id }
    }
}

// MARK: - GamePhaseProtocol

/// 遊戲階段協議
/// 每個階段需實現此協議來定義其生命週期行為
nonisolated protocol GamePhaseProtocol: Sendable {
    
    /// 此 Handler 處理的階段類型
    var phaseType: GamePhase { get }
    
    /// 階段需要哪些玩家完成
    /// - Parameter allPlayers: 所有玩家
    /// - Returns: 需要完成此階段的玩家 ID 列表
    func getRequiredPlayers(allPlayers: [Player]) -> [String]
    
    /// 階段開始時執行（Host 調用）
    /// - Parameter context: 階段上下文
    func onPhaseStart(context: PhaseContext) async throws
    
    /// 處理玩家提交（Host 調用）
    /// - Parameters:
    ///   - playerId: 提交的玩家 ID
    ///   - submission: 提交內容
    ///   - context: 階段上下文
    /// - Returns: 是否需要額外處理（如果返回 true，將繼續執行預設的進度更新）
    func handleSubmission(playerId: String, submission: GameSubmission, context: PhaseContext) async throws -> Bool
    
    /// 所有玩家完成後執行（Host 調用）
    /// - Parameter context: 階段上下文
    /// - Returns: 下一階段的狀態（phase, round, subPhase），nil 表示不自動轉換
    func onPhaseEnd(context: PhaseContext) async throws -> SyncGameState?
    
    /// Mock 玩家自動提交（DEBUG 用）
    /// - Parameters:
    ///   - playerId: Mock 玩家 ID
    ///   - context: 階段上下文
    func autoSubmitForMockPlayer(playerId: String, context: PhaseContext) async throws
}

// MARK: - Default Implementations

nonisolated extension GamePhaseProtocol {
    
    /// 預設：所有玩家都需要完成
    func getRequiredPlayers(allPlayers: [Player]) -> [String] {
        return allPlayers.map { $0.id }
    }
    
    /// 預設：階段開始時無特殊處理
    func onPhaseStart(context: PhaseContext) async throws {
        // 預設無操作
    }
    
    /// 預設：提交處理返回 true，使用預設的進度更新邏輯
    func handleSubmission(playerId: String, submission: GameSubmission, context: PhaseContext) async throws -> Bool {
        return true
    }
}

// MARK: - BasePhaseHandler

/// 基礎階段處理器
/// 提供強制執行的生命週期管理，確保階段轉換時正確清理狀態
///
/// 使用方式：
/// ```swift
/// final class MyPhaseHandler: BasePhaseHandler {
///     override var phaseType: GamePhase { .myPhase }
///
///     override func performPhaseEndLogic(context: PhaseContext) async throws -> SyncGameState? {
///         // 自定義結束邏輯
///         return SyncGameState(phase: .nextPhase, round: 1)
///     }
/// }
/// ```
nonisolated class BasePhaseHandler: GamePhaseProtocol, @unchecked Sendable {
    
    // MARK: - Abstract Properties (子類必須覆寫)
    
    /// 此 Handler 處理的階段類型（子類必須覆寫）
    var phaseType: GamePhase {
        fatalError("Subclass must override phaseType")
    }
    
    // MARK: - Template Method Pattern
    
    /// 子類實現：階段結束的自定義邏輯
    /// - Parameter context: 階段上下文
    /// - Returns: 下一階段狀態，nil 表示不自動轉換
    func performPhaseEndLogic(context: PhaseContext) async throws -> SyncGameState? {
        fatalError("Subclass must override performPhaseEndLogic")
    }
    
    /// 子類實現：設置下一階段的進度（可選覆寫）
    /// - Parameter context: 階段上下文
    /// - Returns: 新的進度
    func createNextPhaseProgress(context: PhaseContext) -> GameProgress {
        // 預設：所有玩家都需要完成
        return .requiring(context.playerIds)
    }
    
    // MARK: - Final Implementation (強制生命週期)
    
    /// 階段結束處理（強制執行清理）
    /// - 子類不應覆寫此方法，應覆寫 `performPhaseEndLogic`
    final func onPhaseEnd(context: PhaseContext) async throws -> SyncGameState? {
        DomainLog.gameImportant("📍 \(phaseType) phase ending...")
        
        // Step 1: 強制清除所有 submissions
        for playerId in context.allPlayerIds {
            try await context.syncService.clearSubmission(playerId)
        }
        DomainLog.gameImportant("🧹 Cleared all submissions for \(phaseType)")
        
        // Step 2: 執行子類的結束邏輯
        guard let nextState = try await performPhaseEndLogic(context: context) else {
            return nil
        }
        
        // Step 3: 設置新階段的進度
        let newProgress = createNextPhaseProgress(context: context)
        try await context.syncService.updateProgress(newProgress)
        DomainLog.gameImportant("📊 Progress reset for next phase")
        
        return nextState
    }
    
    // MARK: - Default Implementations (可選覆寫)
    
    func getRequiredPlayers(allPlayers: [Player]) -> [String] {
        return allPlayers.map { $0.id }
    }
    
    func onPhaseStart(context: PhaseContext) async throws {
        DomainLog.gameImportant("📍 \(phaseType) phase started (round \(context.round))")
    }
    
    func handleSubmission(playerId: String, submission: GameSubmission, context: PhaseContext) async throws -> Bool {
        return true
    }
    
    func autoSubmitForMockPlayer(playerId: String, context: PhaseContext) async throws {
        fatalError("Subclass must override autoSubmitForMockPlayer")
    }
    
    // MARK: - Reusable Methods for Confirmation Phases
    
    /// 通用的確認提交處理（用於純確認階段如 reveal、scoring）
    /// - Returns: true 表示確認成功
    func handleConfirmationSubmission(playerId: String, submission: GameSubmission, phaseName: String) -> Bool {
        guard case .confirm = submission.data else {
            DomainLog.warning("⚠️ \(phaseName) only accepts confirm submissions")
            return false
        }
        DomainLog.gameImportant("✅ Player \(playerId) confirmed \(phaseName)")
        return true
    }
    
    /// Mock 玩家自動確認（用於純確認階段）
    func autoSubmitConfirmation(for playerId: String, context: PhaseContext, phaseName: String) async throws {
        let delay = Double.random(in: 0.8...1.5)
        try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        
        let submission = GameSubmission(
            playerId: playerId,
            type: .confirmation,
            data: .confirm(confirmed: true)
        )
        try await context.syncService.submitActionForPlayer(playerId, submission: submission)
        DomainLog.game("🤖 Mock \(playerId) auto-confirmed \(phaseName) after \(String(format: "%.1f", delay))s")
    }
}
