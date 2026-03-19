//
//  ActionExecutionManager.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/2/10.
//  負責管理行動階段的卡牌執行佇列與流程
//

import Foundation
import Combine

// MARK: - ActionExecutionManagerDelegate

/// ActionExecutionManager 委派協議
@MainActor
protocol ActionExecutionManagerDelegate: AnyObject {
    func executionManager(_ manager: ActionExecutionManager, didCompleteWithError error: Error?)
    func executionManager(_ manager: ActionExecutionManager, didAdvanceToSubPhase subPhase: ActionSubPhase?)
}

// MARK: - ActionExecutionManager

/// 行動階段執行管理器
/// 負責執行佇列管理、卡牌收集排序、Firebase 同步、執行流程控制
@MainActor
final class ActionExecutionManager: ObservableObject, CardExecutionUseCaseProtocol {

    // MARK: - Properties

    private weak var context: HandlerContext?
    private weak var delegate: ActionExecutionManagerDelegate?
    private var cancellables = Set<AnyCancellable>()

    /// 執行佇列（Host 用於行動階段的卡牌執行順序）
    var executionQueue: [(playerId: String, card: NinjaCard)] = []
    
    /// 同步到 Firebase 的完整執行時間軸（包含已完成/互動中狀態）
    private var executionTimelineEntries: [ExecutionQueueEntry] = []

    /// 計分依賴（在 startExecution 前由 GameViewModel 設置）
    private var scoringProcessedForRound: Int?
    private var calculateRoundScoring: (() async throws -> ScoringResult)?

    // MARK: - Computed Properties (透過 context 訪問)

    private var syncService: (any GameSessionGateway)? { context?.syncService }
    private var isHost: Bool { context?.isHost ?? false }
    private var allPlayers: [Player] { context?.players ?? [] }
    private var players: [Player] { context?.players ?? [] }
    private var roundParticipantPlayers: [Player] { context?.roundParticipantPlayers ?? players }
    private var alivePlayers: [Player] { roundParticipantPlayers.filter { $0.isAlive } }
    private var subPhase: ActionSubPhase? { context?.subPhase }
    private var round: Int { context?.round ?? 1 }

    // MARK: - Initialization

    init() {}

    func setContext(_ context: HandlerContext) {
        self.context = context
    }

    func setDelegate(_ delegate: ActionExecutionManagerDelegate) {
        self.delegate = delegate
    }

    // MARK: - Scoring Configuration

    /// 設置計分依賴（每次 startExecution 前由 GameViewModel 調用）
    func setScoringDependencies(
        scoringProcessedForRound: Int?,
        calculateRoundScoring: @escaping () async throws -> ScoringResult
    ) {
        self.scoringProcessedForRound = scoringProcessedForRound
        self.calculateRoundScoring = calculateRoundScoring
    }

    // MARK: - Public Methods

    /// 開始執行階段：收集所有選牌，按編號排序，開始執行第一張
    func startExecution(
        for subPhase: ActionSubPhase,
        submissionCache: [String: GameSubmission],
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws {
        guard let syncService = syncService else { return }

        Logger.gameImportant("🎬 Starting execution for \(subPhase.displayName)")

        // 1-2. 收集並排序要執行的卡牌
        let cardsToExecute = collectCardsToExecute(from: submissionCache, subPhase: subPhase)

        // 3. Host 從 Firebase 移除選中的卡牌
        try await removeSelectedCardsFromHands(submissionCache: submissionCache, syncService: syncService)

        // 4-5. 清除所有玩家提交
        for player in allPlayers {
            try await syncService.clearSubmission(player.id)
        }

        // 6. 記錄出牌日誌
        try await recordCardPlayLogs(cardsToExecute: cardsToExecute, subPhase: subPhase, syncService: syncService)

        // 7. 如果沒有牌要執行，直接進入下一子階段
        if cardsToExecute.isEmpty {
            Logger.gameImportant("⏭️ No cards to execute, advancing to next sub-phase")
            executionTimelineEntries.removeAll()
            try await syncQueueToFirebase()
            try await advanceToNextSubPhase()
            return
        }

        // 8. 初始化完整執行時間軸（保留已完成卡，不做 remove）
        executionTimelineEntries = cardsToExecute.map { item in
            ExecutionQueueEntry(
                playerId: item.playerId,
                cardId: item.card.id.uuidString,
                cardType: item.card.type.rawValue,
                cardNumber: item.card.number,
                status: .queued
            )
        }
        try await syncQueueToFirebase()
        
        // 控制流程用佇列（除了第一張）
        executionQueue = Array(cardsToExecute.dropFirst())

        // 9. 開始執行第一張牌
        let first = cardsToExecute[0]
        try await executeFirstCard(
            card: first.card,
            playerId: first.playerId,
            subPhase: subPhase,
            processedExecutionKeyUpdater: processedExecutionKeyUpdater
        )
    }

    // MARK: - startExecution Helpers

    /// 從提交緩存收集並排序要執行的卡牌
    private func collectCardsToExecute(
        from submissionCache: [String: GameSubmission],
        subPhase: ActionSubPhase
    ) -> [(playerId: String, card: NinjaCard)] {
        var cards: [(playerId: String, card: NinjaCard)] = []
        for (playerId, submission) in submissionCache {
            if case .cardSelection(let data) = submission.data, !data.skipped {
                for card in data.cards where card.type == subPhase.cardType {
                    cards.append((playerId, card))
                    Logger.gameImportant("📋 Collected: \(playerId) → \(card.displayText)")
                }
            }
        }
        cards = ExecutionQueuePolicy.sortedByCardNumber(cards)
        Logger.gameImportant("📋 Total cards to execute: \(cards.count)")
        return cards
    }

    /// Host 從 Firebase 移除所有玩家已選中的卡牌
    private func removeSelectedCardsFromHands(
        submissionCache: [String: GameSubmission],
        syncService: any GameSessionGateway
    ) async throws {
        var playerCardsToRemove: [String: [NinjaCard]] = [:]
        for (playerId, submission) in submissionCache {
            if case .cardSelection(let data) = submission.data, !data.skipped {
                playerCardsToRemove[playerId, default: []].append(contentsOf: data.cards)
            }
        }
        for (playerId, cardsToRemove) in playerCardsToRemove {
            let playerHand = try await syncService.getPlayerHandForHost(playerId)
            let remainingHand = playerHand.filter { handCard in
                !cardsToRemove.contains(where: { $0.id == handCard.id })
            }
            try await syncService.updatePlayerHand(playerId, cards: remainingHand)
            Logger.gameImportant("🗑️ Firebase: Removed \(cardsToRemove.count) cards from \(playerId), remaining: \(remainingHand.count)")
        }
    }

    /// 記錄出牌和跳過日誌到 Firebase
    private func recordCardPlayLogs(
        cardsToExecute: [(playerId: String, card: NinjaCard)],
        subPhase: ActionSubPhase,
        syncService: any GameSessionGateway
    ) async throws {
        for (playerId, card) in cardsToExecute {
            let entry = GameLogEntry.cardPlayed(
                actorId: playerId,
                actorName: playerName(playerId),
                card: card
            )
            try await syncService.appendLog(entry)
        }
        let playersWhoPlayed = Set(cardsToExecute.map { $0.playerId })
        for player in roundParticipantPlayers where !playersWhoPlayed.contains(player.id) {
            let entry = GameLogEntry.cardSkipped(
                actorId: player.id,
                actorName: player.displayName,
                phaseName: subPhase.displayName
            )
            try await syncService.appendLog(entry)
        }
    }

    /// 執行下一張牌，或進入下一子階段
    /// 迭代結果：決定主循環的下一步
    private enum QueueStepResult {
        case skip       // 跳過此牌，繼續下一張
        case waiting    // 等待玩家操作，暫停循環
    }

    func advanceToNextCard(
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws {
        guard let syncService = syncService,
              let currentSubPhase = subPhase else { return }

        while !executionQueue.isEmpty {
            let next = executionQueue.removeFirst()
            let result = try await processQueueEntry(
                next, subPhase: currentSubPhase, syncService: syncService,
                processedExecutionKeyUpdater: processedExecutionKeyUpdater
            )
            switch result {
            case .skip: continue
            case .waiting: return
            }
        }

        // 所有牌執行完畢，進入下一子階段
        Logger.gameImportant("✅ All cards executed for \(currentSubPhase.displayName)")
        try await advanceToNextSubPhase()
    }

    /// 處理佇列中的單張牌：跳過死亡玩家、嘗試直接執行、或等待目標選擇
    private func processQueueEntry(
        _ entry: (playerId: String, card: NinjaCard),
        subPhase: ActionSubPhase,
        syncService: any GameSessionGateway,
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws -> QueueStepResult {
        // 死亡玩家跳過
        let deadCheckPlayer = players.first(where: { $0.id == entry.playerId })
        if ExecutionQueuePolicy.shouldSkipExecution(player: deadCheckPlayer) {
            Logger.gameImportant("⏭️ Skipping card execution for dead player: \(deadCheckPlayer?.displayName ?? entry.playerId)")
            try await updateQueueEntry(
                matchingPlayerId: entry.playerId,
                card: entry.card,
                status: .skipped,
                note: "玩家已死亡，跳過執行"
            )
            let logEntry = GameLogEntry.cardSkipped(
                actorId: entry.playerId,
                actorName: deadCheckPlayer?.displayName ?? entry.playerId,
                phaseName: "死亡，無法執行 \(entry.card.displayText)"
            )
            try await syncService.appendLog(logEntry)
            return .skip
        }

        // 跨階段執行警告：當牌的類型與當前子階段不匹配時記錄 warning
        if let expectedSubPhase = entry.card.type.actionSubPhase, expectedSubPhase != subPhase {
            Logger.warning("⚠️ Cross-phase execution detected: card.type=\(entry.card.type.rawValue) (expects \(expectedSubPhase.displayName)) but current subPhase=\(subPhase.displayName). Handler lookup uses card.type, not subPhase.")
        }

        // 清除已處理的執行鍵值
        processedExecutionKeyUpdater(nil)
        Logger.gameImportant("🎯 Next execution: \(entry.playerId) → \(entry.card.displayText)")
        try await updateQueueEntry(
            matchingPlayerId: entry.playerId,
            card: entry.card,
            status: .executing,
            note: nil
        )

        // 嘗試無目標直接執行
        let directOutcome = try await tryExecuteWithoutTarget(
            card: entry.card, playerId: entry.playerId,
            subPhase: subPhase, syncService: syncService
        )
        switch directOutcome {
        case .paused: return .waiting
        case .completed:
            try await updateQueueEntry(
                matchingPlayerId: entry.playerId,
                card: entry.card,
                status: .completed,
                note: "效果已完成"
            )
            return .skip
        case .skipped: break
        }

        // 嘗試在無有效目標時直接執行
        if try await tryExecuteWithNoValidTargets(
            card: entry.card, playerId: entry.playerId, subPhase: subPhase
        ) {
            try await updateQueueEntry(
                matchingPlayerId: entry.playerId,
                card: entry.card,
                status: .completed,
                note: "無合法目標，已結束"
            )
            return .skip
        }

        // 設置目標選擇：等待玩家操作
        try await setupTargetSelection(
            entry: entry, subPhase: subPhase, syncService: syncService
        )
        return .waiting
    }

    /// 設置目標選擇狀態：建立 CurrentExecution 並等待玩家操作
    private func setupTargetSelection(
        entry: (playerId: String, card: NinjaCard),
        subPhase: ActionSubPhase, syncService: any GameSessionGateway
    ) async throws {
        let execution = CurrentExecution(
            playerId: entry.playerId,
            cardNumber: entry.card.number,
            cardType: entry.card.type.rawValue,
            cardId: entry.card.id.uuidString
        )
        let state = SyncGameState.action(
            subPhase: subPhase, step: .execution, round: round,
            currentExecution: execution, revealedInfo: nil
        )
        try await updateQueueEntry(
            matchingPlayerId: entry.playerId,
            card: entry.card,
            status: .selectingTarget,
            note: "等待選擇目標"
        )
        try await syncService.updateState(state)
        try await syncService.updateProgress(.requiring(entry.playerId))
    }

    // MARK: - Private Helper Methods

    /// 執行第一張牌（複用 processQueueEntry 的共用邏輯）
    private func executeFirstCard(
        card: NinjaCard,
        playerId: String,
        subPhase: ActionSubPhase,
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws {
        guard syncService != nil else { return }

        let entry = (playerId: playerId, card: card)
        let result = try await processQueueEntry(
            entry, subPhase: subPhase, syncService: syncService!,
            processedExecutionKeyUpdater: processedExecutionKeyUpdater
        )

        // processQueueEntry 返回 .skip 表示牌已直接執行完成，需推進流程
        if case .skip = result {
            try await advanceAfterDirectExecution(processedExecutionKeyUpdater: processedExecutionKeyUpdater)
        }
        // .waiting 表示等待玩家操作，不需額外處理
    }

    /// 直接執行完成後推進：繼續下一張牌或進入下一子階段
    private func advanceAfterDirectExecution(
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws {
        if executionQueue.isEmpty {
            try await advanceToNextSubPhase()
        } else {
            try await advanceToNextCard(
                processedExecutionKeyUpdater: processedExecutionKeyUpdater
            )
        }
    }

    /// 進入下一子階段
    private func advanceToNextSubPhase() async throws {
        guard let syncService = syncService,
              let currentSubPhase = subPhase else { return }

        executionQueue.removeAll()
        executionTimelineEntries.removeAll()
        try await syncQueueToFirebase()

        if let nextSubPhase = currentSubPhase.next {
            Logger.gameImportant("📍 Advancing to \(nextSubPhase.displayName)")

            let state = SyncGameState.action(
                subPhase: nextSubPhase, step: .cardSelection, round: round
            )
            try await syncService.updateState(state)
            try await syncService.updateProgress(.requiringAll(alivePlayers))
            delegate?.executionManager(self, didAdvanceToSubPhase: nextSubPhase)
        } else {
            try await enterRevealPhase(syncService: syncService)
        }
    }

    /// 所有行動子階段完成，計分並進入揭示階段
    private func enterRevealPhase(
        syncService: any GameSessionGateway
    ) async throws {
        Logger.gameImportant("📍 All action sub-phases complete, entering reveal phase")

        // 先清除所有 submissions，避免舊數據被新階段的 observer 觸發
        for player in allPlayers {
            try await syncService.clearSubmission(player.id)
        }

        // 防止重複計分：只有當 scoringProcessedForRound == 當前 round 時才跳過
        if let scoringRound = scoringProcessedForRound, scoringRound == round {
            Logger.warning("⚠️ Scoring already processed for round \(round), skipping duplicate")
            return
        }

        guard let calculateScoring = calculateRoundScoring else {
            Logger.error("❌ Calculate round scoring function not provided")
            return
        }

        // 計算結算結果
        Logger.gameImportant("📊 Calculating round scoring before reveal...")
        let scoringResult = try await calculateScoring()
        Logger.gameImportant("✅ Round scoring complete: \(scoringResult.result.winnerDisplayText)")

        // 標記本回合已計分，防止重複計分
        scoringProcessedForRound = round

        // 揭示本回合參與者的陣營 + 寫入結算結果
        try await syncService.revealFactions(for: roundParticipantPlayers.map(\.id))

        var state = SyncGameState.reveal(round: round)
        state.roundResult = scoringResult.result
        state.drawnTokens = scoringResult.drawnTokens
        if !scoringResult.finalWinners.isEmpty {
            state.finalWinners = scoringResult.finalWinners
        }
        try await syncService.updateState(state)
        try await syncService.updateProgress(.requiringAll(roundParticipantPlayers))
        delegate?.executionManager(self, didAdvanceToSubPhase: nil)
    }

    // MARK: - Direct Execution Helpers

    /// 無目標直接執行的結果
    private enum DirectExecutionOutcome {
        case paused      // 有 pendingInteraction，暫停等待玩家回應
        case completed   // 已記錄 log，可繼續下一張
        case skipped     // 不適用（卡牌需要選目標）
    }

    /// 嘗試無目標直接執行卡牌（騙徒等不需選目標的牌）
    /// - Returns: 執行結果，呼叫者根據 outcome 決定後續流程
    private func tryExecuteWithoutTarget(
        card: NinjaCard,
        playerId: String,
        subPhase: ActionSubPhase,
        syncService: any GameSessionGateway
    ) async throws -> DirectExecutionOutcome {
        guard let handler = getHandlerForCard(card),
              handler.getTargetRequirement(for: card) == .none else {
            return .skipped
        }

        Logger.gameImportant("⚡ No target required, executing directly")
        guard let phaseContext = makePhaseContext() else { return .skipped }

        let result = try await handler.executeCard(
            card: card,
            playerId: playerId,
            targetId: "",
            secondTargetId: nil,
            context: phaseContext
        )
        Logger.gameImportant("✅ Effect executed: \(result.description)")

        // 檢查是否有待處理互動（如掘墓人選擇）
        if let interaction = result.pendingInteraction {
            Logger.gameImportant("⏸️ Execution paused for interaction: \(interaction.type) from \(interaction.fromPlayerId)")
            try await setupPausedExecution(
                card: card, playerId: playerId, subPhase: subPhase,
                syncService: syncService, interaction: interaction
            )
            return .paused
        }

        // 騙徒效果由各自 executor/handler 寫入完整 log，避免重複摘要
        if card.type != .trickster {
            let logEntry = GameLogEntry(
                type: .cardExecuted,
                actorId: playerId,
                actorName: playerName(playerId),
                cardType: card.type,
                cardNumber: card.number,
                publicMessage: result.description,
                isHighlight: false
            )
            try await syncService.appendLog(logEntry)
        }
        return .completed
    }

    /// 暫停執行並設置互動狀態（如掘墓人選擇）
    private func setupPausedExecution(
        card: NinjaCard, playerId: String, subPhase: ActionSubPhase,
        syncService: any GameSessionGateway, interaction: PendingInteraction
    ) async throws {
        try await syncService.clearSubmission(playerId)

        let execution = CurrentExecution(
            playerId: playerId,
            cardNumber: card.number,
            cardType: card.type.rawValue,
            cardId: card.id.uuidString
        )
        let state = SyncGameState.action(
            subPhase: subPhase, step: .execution, round: round,
            currentExecution: execution, pendingInteraction: interaction
        )
        try await updateQueueEntry(
            matchingPlayerId: playerId,
            card: card,
            status: .interacting,
            note: "等待互動操作"
        )
        try await syncService.updateState(state)

        let progress = GameProgress.requiring(interaction.fromPlayerId)
        try await syncService.updateProgress(progress)
    }

    /// 嘗試在無有效目標時直接執行卡牌
    /// - Returns: true 表示已執行（無有效目標），false 表示有有效目標需正常流程
    private func tryExecuteWithNoValidTargets(
        card: NinjaCard,
        playerId: String,
        subPhase: ActionSubPhase
    ) async throws -> Bool {
        guard let handler = getHandlerForCard(card),
              handler.getTargetRequirement(for: card) != .none else {
            return false
        }

        let targetValidator = DefaultTargetValidator()
        let effect = card.cardEffect
        let gameContext = GameContext(
            players: roundParticipantPlayers,
            currentPlayerId: playerId,
            honorTokens: context?.playerHonorTokens ?? [:]
        )
        let validTargets = targetValidator.validTargets(for: effect, from: playerId, in: gameContext)

        guard validTargets.isEmpty else { return false }

        Logger.warning("⚠️ No valid targets available for \(card.displayText), executing with empty target")
        guard let phaseContext = makePhaseContext() else { return false }

        let result = try await handler.executeCard(
            card: card,
            playerId: playerId,
            targetId: "",
            secondTargetId: nil,
            context: phaseContext
        )
        Logger.gameImportant("✅ Effect executed (no valid targets): \(result.description)")
        return true
    }

    // MARK: - Name Lookup

    private func playerName(_ id: String) -> String {
        allPlayers.first { $0.id == id }?.displayName ?? "Unknown"
    }

    // MARK: - Queue Persistence

    /// 將執行佇列同步到 Firebase（斷線恢復用）
    private func syncQueueToFirebase() async throws {
        guard let syncService = syncService else { return }
        try await syncService.updateExecutionQueue(
            executionTimelineEntries.isEmpty ? nil : executionTimelineEntries
        )
    }

    /// 更新單一佇列卡片（供 SubmissionHandler / 互動流程回填目標與狀態）
    func updateQueueEntry(
        matching execution: CurrentExecution,
        status: ExecutionQueueStatus? = nil,
        targetIds: [String]? = nil,
        targetNames: [String]? = nil,
        note: String? = nil
    ) async throws {
        guard let index = findEntryIndex(matching: execution) else { return }
        if let status { executionTimelineEntries[index].status = status }
        if let targetIds { executionTimelineEntries[index].targetIds = targetIds }
        if let targetNames { executionTimelineEntries[index].targetNames = targetNames }
        if let note { executionTimelineEntries[index].note = note }
        try await syncQueueToFirebase()
    }
    
    /// 掘墓人立即使用：把新卡插到「當前執行卡」之後，並排入下一張執行
    func enqueueImmediateExecutionCardAfterCurrent(
        playerId: String,
        card: NinjaCard,
        sourceNote: String = "掘墓人立即使用"
    ) async throws {
        // 防重入：同一卡不重複插入
        let alreadyExistsInTimeline = executionTimelineEntries.contains {
            $0.playerId == playerId && $0.cardId == card.id.uuidString
        }
        if alreadyExistsInTimeline {
            Logger.warning("⚠️ [Queue] Immediate execution card already exists in timeline: \(card.displayText)")
            return
        }
        
        // 預設插在尾端；若有 currentExecution，則插在其後方
        var insertIndex = executionTimelineEntries.count
        if let current = context?.currentExecution,
           let currentIndex = findEntryIndex(matching: current) {
            if executionTimelineEntries[currentIndex].status != .completed,
               executionTimelineEntries[currentIndex].status != .skipped {
                executionTimelineEntries[currentIndex].status = .completed
                executionTimelineEntries[currentIndex].note = "掘墓人互動完成"
            }
            insertIndex = min(currentIndex + 1, executionTimelineEntries.count)
        }
        
        executionTimelineEntries.insert(
            ExecutionQueueEntry(
                playerId: playerId,
                cardId: card.id.uuidString,
                cardType: card.type.rawValue,
                cardNumber: card.number,
                status: .queued,
                note: sourceNote
            ),
            at: insertIndex
        )
        
        let alreadyExistsInRuntimeQueue = executionQueue.contains {
            $0.playerId == playerId && $0.card.id == card.id
        }
        if !alreadyExistsInRuntimeQueue {
            // 執行順序：立即使用卡應該在下一張執行
            executionQueue.insert((playerId: playerId, card: card), at: 0)
        }
        
        try await syncQueueToFirebase()
    }
    
    private func updateQueueEntry(
        matchingPlayerId playerId: String,
        card: NinjaCard,
        status: ExecutionQueueStatus? = nil,
        targetIds: [String]? = nil,
        targetNames: [String]? = nil,
        note: String? = nil
    ) async throws {
        guard let index = findEntryIndex(playerId: playerId, card: card) else { return }
        if let status { executionTimelineEntries[index].status = status }
        if let targetIds { executionTimelineEntries[index].targetIds = targetIds }
        if let targetNames { executionTimelineEntries[index].targetNames = targetNames }
        if let note { executionTimelineEntries[index].note = note }
        try await syncQueueToFirebase()
    }
    
    private func findEntryIndex(matching execution: CurrentExecution) -> Int? {
        if let cardId = execution.cardId {
            if let exactIndex = executionTimelineEntries.firstIndex(
                where: { $0.playerId == execution.playerId && $0.cardId == cardId }
            ) {
                return exactIndex
            }
        }
        
        return executionTimelineEntries.firstIndex(where: {
            $0.playerId == execution.playerId
                && $0.cardType == execution.cardType
                && $0.cardNumber == execution.cardNumber
                && $0.status != .completed
                && $0.status != .skipped
        }) ?? executionTimelineEntries.firstIndex(where: {
            $0.playerId == execution.playerId
                && $0.cardType == execution.cardType
                && $0.cardNumber == execution.cardNumber
        })
    }
    
    private func findEntryIndex(playerId: String, card: NinjaCard) -> Int? {
        executionTimelineEntries.firstIndex(where: {
            $0.playerId == playerId && $0.cardId == card.id.uuidString
        }) ?? executionTimelineEntries.firstIndex(where: {
            $0.playerId == playerId
                && $0.cardType == card.type.rawValue
                && $0.cardNumber == card.number
                && $0.status != .completed
                && $0.status != .skipped
        })
    }

    // MARK: - Context Helper Methods

    /// 獲取子階段處理器
    private func getSubPhaseHandler(for subPhase: ActionSubPhase) -> ActionSubPhaseHandler? {
        return context?.getSubPhaseHandler(for: subPhase)
    }

    /// 用 card.type 查找對應 handler
    private func getHandlerForCard(_ card: NinjaCard) -> ActionSubPhaseHandler? {
        return context?.getHandlerForCard(card)
    }

    /// 建立 PhaseContext
    private func makePhaseContext() -> PhaseContext? {
        return context?.makePhaseContext()
    }

}
