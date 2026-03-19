//
//  GameUseCaseProtocols.swift
//  NinjaNight
//
//  Application 層遊戲用例協議定義
//  為 SubmissionHandler、ActionExecutionManager、PhaseTransitionCoordinator 定義協議
//

import Foundation

// MARK: - SubmissionUseCaseProtocol

/// 提交處理協議
@MainActor
protocol SubmissionUseCaseProtocol: AnyObject {
    /// 已處理的執行鍵值
    var processedExecutionKey: String? { get set }

    /// 提交緩存
    var submissionCache: [String: GameSubmission] { get set }

    /// 初始化遊戲（Host 專用）
    func initializeGame() async throws

    /// 開始監聽提交（Host 專用）
    func startObservingSubmissions()

    /// 停止監聽提交
    func stopObservingSubmissions()

    /// 處理提交（主要路由方法）
    func handleSubmission(playerId: String, submission: GameSubmission) async

    /// 處理反制牌確認
    func handleCounterCardConfirmation(playerId: String, interaction: PendingInteraction) async throws

    /// 處理還施僧確認
    func handleReflectorConfirmation(attackerId: String) async throws
}

// MARK: - CardExecutionUseCaseProtocol

/// 卡牌執行管理協議
@MainActor
protocol CardExecutionUseCaseProtocol: AnyObject {
    /// 執行佇列
    var executionQueue: [(playerId: String, card: NinjaCard)] { get set }

    /// 設置計分依賴
    func setScoringDependencies(
        scoringProcessedForRound: Int?,
        calculateRoundScoring: @escaping () async throws -> ScoringResult
    )

    /// 開始執行階段
    func startExecution(
        for subPhase: ActionSubPhase,
        submissionCache: [String: GameSubmission],
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws

    /// 執行下一張牌
    func advanceToNextCard(
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws

    /// 更新佇列項目狀態
    func updateQueueEntry(
        matching execution: CurrentExecution,
        status: ExecutionQueueStatus?,
        targetIds: [String]?,
        targetNames: [String]?,
        note: String?
    ) async throws

    /// 掘墓人立即使用：把新卡插入佇列並立即執行
    func enqueueImmediateExecutionCardAfterCurrent(
        playerId: String,
        card: NinjaCard,
        sourceNote: String
    ) async throws
}

// MARK: - PhaseTransitionUseCaseProtocol

/// 階段轉換協議
@MainActor
protocol PhaseTransitionUseCaseProtocol: AnyObject {
    /// 處理所有玩家完成當前階段
    func handleAllPlayersCompleted(
        executingPhases: Set<GamePhase>,
        submissionCache: [String: GameSubmission],
        submissionCacheUpdater: @escaping () -> Void,
        processedExecutionKeyUpdater: @escaping (String?) -> Void,
        startExecution: @escaping (ActionSubPhase) async throws -> Void,
        advanceToNextCard: @escaping () async throws -> Void
    ) async

    /// 勝利檢查彈窗結束後的處理
    func proceedAfterVictoryCheck(
        finalWinners: [String]?,
        showVictoryCheckPopupUpdater: @escaping (Bool) -> Void
    ) async throws

    /// 輪數顯示階段倒數結束
    func roundIntroTimeUp() async throws

    /// 取得持有特定牌的玩家 ID 列表
    func getPlayersWithCard(_ cardType: NinjaCardType) -> [String]

    /// 取得當前遊戲的流派分佈數量
    func getFactionCounts() -> (lotus: Int, crane: Int, ronin: Int)
}
