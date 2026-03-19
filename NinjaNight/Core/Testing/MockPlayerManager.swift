//
//  MockPlayerManager.swift
//  NinjaNight
//
//  Mock 玩家管理器
//  統一管理 Mock 玩家的自動操作生命週期
//

import Foundation

// MARK: - MockPlayerManagerProtocol

/// Mock 玩家管理器協議
@MainActor
protocol MockPlayerManagerProtocol {
    /// Mock 玩家 IDs
    var mockPlayerIds: [String] { get }
    
    /// 當進度更新時調用，檢查並處理 Mock 玩家自動提交
    /// - Parameters:
    ///   - waitingPlayers: 等待中的玩家列表
    ///   - targetPhase: 觸發時的目標階段
    ///   - handlerProvider: 回調函數，用於在執行時獲取最新的 Handler 和 Context
    func onProgressUpdated(
        waitingPlayers: [String],
        targetPhase: GamePhase,
        handlerProvider: @escaping () -> (handler: (any GamePhaseProtocol)?, context: PhaseContext?, currentPhase: GamePhase)
    ) async

    /// Host 臨時接管某玩家為 mock
    func addForcedMockPlayer(_ playerId: String)
    func removeForcedMockPlayer(_ playerId: String)
    func isAutomatedPlayer(_ playerId: String) -> Bool
}

// MARK: - MockPlayerManager

/// Mock 玩家管理器實現
@MainActor
final class MockPlayerManager: MockPlayerManagerProtocol {
    
    // MARK: - Properties
    
    private var baseMockPlayerIds: Set<String>
    private var forcedMockPlayerIds: Set<String> = []

    /// Mock 玩家 IDs（內建 mock + host 臨時接管）
    var mockPlayerIds: [String] {
        Array(baseMockPlayerIds.union(forcedMockPlayerIds))
    }
    
    /// 正在處理中的 Mock 玩家及其 targetPhase（避免同 phase 重複觸發）
    private var processingMockPhases: [String: GamePhase] = [:]
    
    // MARK: - Lifecycle
    
    init(players: [Player]) {
        self.baseMockPlayerIds = Set(players.filter { $0.id.hasPrefix("mock_") }.map { $0.id })
        Logger.game("🤖 MockPlayerManager initialized with \(mockPlayerIds.count) mock players")
    }

    func addForcedMockPlayer(_ playerId: String) {
        forcedMockPlayerIds.insert(playerId)
        Logger.gameImportant("🤖 [Takeover] Added forced mock player: \(playerId)")
    }

    func removeForcedMockPlayer(_ playerId: String) {
        forcedMockPlayerIds.remove(playerId)
        Logger.gameImportant("🤖 [Takeover] Removed forced mock player: \(playerId)")
    }

    func isAutomatedPlayer(_ playerId: String) -> Bool {
        baseMockPlayerIds.contains(playerId) || forcedMockPlayerIds.contains(playerId)
    }
    
    // MARK: - MockPlayerManagerProtocol
    
    func onProgressUpdated(
        waitingPlayers: [String],
        targetPhase: GamePhase,
        handlerProvider: @escaping () -> (handler: (any GamePhaseProtocol)?, context: PhaseContext?, currentPhase: GamePhase)
    ) async {
        // 找出在等待列表中的 Mock 玩家
        let waitingMocks = mockPlayerIds.filter { waitingPlayers.contains($0) }
        
        guard !waitingMocks.isEmpty else { return }
        
        Logger.game("🤖 MockPlayerManager: \(waitingMocks.count) mock players waiting for \(targetPhase)")
        
        for mockId in waitingMocks {
            await processAutoSubmission(
                mockId: mockId,
                targetPhase: targetPhase,
                handlerProvider: handlerProvider
            )
        }
    }
    
    // MARK: - Private Methods
    
    /// 單次 Mock 操作生命週期
    private func processAutoSubmission(
        mockId: String,
        targetPhase: GamePhase,
        handlerProvider: @escaping () -> (handler: (any GamePhaseProtocol)?, context: PhaseContext?, currentPhase: GamePhase)
    ) async {
        // 1. 檢查是否已在處理中
        //    允許不同 phase 的任務覆蓋舊任務（避免 phase 變換後 mock 被卡住）
        guard !isProcessing(mockId, forPhase: targetPhase) else {
            Logger.game("🤖 Mock \(mockId) already processing for \(targetPhase), skip")
            return
        }
        
        // 2. 標記為處理中（記錄 targetPhase）
        markProcessing(mockId, phase: targetPhase)
        defer { clearProcessing(mockId) }
        
        // 3. 隨機延遲（模擬真人行為）
        let delayMs = UInt64.random(in: 500_000_000...1_500_000_000)
        Logger.game("🤖 Mock \(mockId) will submit after \(delayMs / 1_000_000)ms")
        try? await Task.sleep(nanoseconds: delayMs)
        
        // 4. 執行時獲取最新的 Handler（關鍵改動！）
        let (handler, context, currentPhase) = await MainActor.run { handlerProvider() }
        
        // 5. 驗證 phase 是否仍然匹配
        guard currentPhase == targetPhase else {
            Logger.game("🤖 Mock \(mockId) phase changed (\(targetPhase) → \(currentPhase)), skip")
            return
        }
        
        // 6. 執行自動提交
        do {
            if let handler = handler, let ctx = context {
                Logger.game("🤖 Mock \(mockId) executing via \(type(of: handler))")
                try await handler.autoSubmitForMockPlayer(playerId: mockId, context: ctx)
                Logger.game("🤖 Mock \(mockId) submitted successfully ✅")
            } else {
                Logger.game("🤖 Mock \(mockId) NO handler or context!")
            }
        } catch {
            Logger.error("❌ Mock \(mockId) submission failed: \(error)")
        }
    }
    
    // MARK: - Thread-safe Processing State
    
    /// 檢查是否已在處理指定 phase
    /// 只有當 mockId 正在處理**相同** phase 時才返回 true
    /// 不同 phase 的任務可以覆蓋舊任務
    private func isProcessing(_ mockId: String, forPhase phase: GamePhase) -> Bool {
        processingMockPhases[mockId] == phase
    }
    
    /// 標記開始處理指定 phase
    private func markProcessing(_ mockId: String, phase: GamePhase) {
        processingMockPhases[mockId] = phase
    }
    
    /// 清除處理狀態
    private func clearProcessing(_ mockId: String) {
        processingMockPhases.removeValue(forKey: mockId)
    }
}
