//
//  SubmissionHandler.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/2/10.
//  負責處理遊戲提交邏輯
//

import Foundation
import Combine

// MARK: - SubmissionHandlerDelegate

/// SubmissionHandler 委派協議
/// 用於通知 ViewModel 提交處理結果
@MainActor
protocol SubmissionHandlerDelegate: AnyObject {
    func submissionHandler(_ handler: SubmissionHandler, didCompleteWithError error: Error?)
    func submissionHandler(_ handler: SubmissionHandler, didUpdateProgress progress: GameProgress)
}

// MARK: - SubmissionHandler

/// 遊戲提交處理器
/// 負責處理遊戲初始化、提交監聽、提交路由等核心邏輯
@MainActor
final class SubmissionHandler: ObservableObject, SubmissionUseCaseProtocol {

    // MARK: - Properties

    private weak var context: HandlerContext?
    private weak var delegate: SubmissionHandlerDelegate?
    private var cancellables = Set<AnyCancellable>()

    /// 提交緩存（用於輪抽選擇和行動選牌）
    var submissionCache: [String: GameSubmission] = [:]

    /// 已處理的執行鍵值（防止重複處理）
    var processedExecutionKey: String?

    /// 提交觀察任務
    private var observationTask: Task<Void, Never>?

    // MARK: - Computed Properties (需要通過 context 訪問)

    private var syncService: (any GameSessionGateway)? { context?.syncService }
    private var isHost: Bool { context?.isHost ?? false }
    private var allPlayers: [Player] { context?.players ?? [] }
    private var phase: GamePhase { context?.phase ?? .waiting }
    private var subPhase: ActionSubPhase? { context?.subPhase }
    private var round: Int { context?.round ?? 1 }
    private var players: [Player] { context?.players ?? [] }
    private var currentExecution: CurrentExecution? { context?.currentExecution }
    private var pendingInteraction: PendingInteraction? {
        get { context?.pendingInteraction }
        set { context?.pendingInteraction = newValue }
    }

    // MARK: - Initialization

    init() {}

    func setContext(_ context: HandlerContext) {
        self.context = context
    }

    func setDelegate(_ delegate: SubmissionHandlerDelegate) {
        self.delegate = delegate
    }

    // MARK: - Public Methods

    /// 初始化遊戲（Host 專用）
    func initializeGame() async throws {
        guard isHost, let syncService = syncService else { return }

        Logger.gameImportant("🎮 Host initializing game...")

        // 1. 初始化榮譽標記池 (全局一次)
        try await syncService.initializeHonorTokenPool()

        // 2. 設置初始進度（所有人需確認流派）
        let progress = GameProgress.requiringAll(allPlayers)
        try await syncService.updateProgress(progress)

        // 3. 進入詳細輪數顯示階段
        // 注意：發牌和陣營分配已移至 RoundIntroPhaseHandler
        var state = SyncGameState.roundIntro(round: 1)
        state.roundParticipation = Dictionary(
            uniqueKeysWithValues: allPlayers.map { ($0.id, RoundParticipationState(mode: .active, isolationRoundsRemaining: 0)) }
        )
        try await syncService.updateState(state)

        // 4. 開始監聽提交
        if isHost {
            startObservingSubmissions()
        }

        Logger.gameImportant("✅ Game initialized - now in roundIntro phase (round 1)")
    }

    /// 開始監聽提交（Host 專用）
    func startObservingSubmissions() {
        guard let syncService = syncService, isHost else { return }

        // 取消舊的觀察任務
        observationTask?.cancel()

        // 建立新的觀察任務
        observationTask = Task {
            for await (playerId, submission) in syncService.observeSubmissions() {
                await self.handleSubmission(playerId: playerId, submission: submission)
            }
        }
    }

    /// 停止監聽提交
    func stopObservingSubmissions() {
        observationTask?.cancel()
        observationTask = nil
    }

    /// 處理提交（主要路由方法）
    func handleSubmission(playerId: String, submission: GameSubmission) async {
        Logger.gameImportant("📥 [handleSubmission] from \(playerId): type=\(submission.type), phase=\(phase)")

        do {
            guard let context = context else { return }
            let progress = context.progress

            // 1. 防止重複處理
            if try await shouldSkipDuplicate(playerId: playerId, submission: submission, progress: progress) {
                return
            }

            // 2. 過濾過期的 confirmation
            if try await shouldRejectStaleConfirmation(playerId: playerId, submission: submission) {
                return
            }

            // 2.5 嚴格閘門：非 required roster 一律忽略（觀戰/隔離/過期路徑）
            if !progress.required.contains(playerId) {
                Logger.gameImportant("⛔️ [Submission] Ignored non-required player submission: \(playerId), type=\(submission.type)")
                try await syncService?.clearSubmission(playerId)
                return
            }

            // 3. 行動執行階段的特殊路由（目標選擇 / 確認）
            if phase == .action, getActionStep() == .execution {
                if try await routeActionExecutionSubmission(
                    playerId: playerId, submission: submission, progress: progress
                ) {
                    return
                }
            }

            // 4. 一般路由：緩存 + 委託階段處理器
            submissionCache[playerId] = submission
            Logger.game("📦 Cached submission for \(playerId)")
            
            let executionBeforeHandling = currentExecution

            var shouldUpdateProgress = true
            if let handler = getCurrentPhaseHandler(),
               let phaseContext = makePhaseContext() {
                shouldUpdateProgress = try await handler.handleSubmission(
                    playerId: playerId, submission: submission, context: phaseContext
                )
            }

            if shouldUpdateProgress, let context = self.context {
                // 優化 A：使用最新 progress 而非入口快照，防止 handler 內部寫入被覆寫
                let freshProgress = context.progress
                if freshProgress.required.contains(playerId) {
                    var newProgress = freshProgress
                    newProgress.markCompleted(playerId)
                    try await syncService?.updateProgress(newProgress)
                    delegate?.submissionHandler(self, didUpdateProgress: newProgress)
                }
            }

            if submission.type == .reaction,
               shouldUpdateProgress,
               let execution = executionBeforeHandling {
                await context.updateExecutionQueueEntry(
                    matching: execution,
                    status: .completed,
                    targetIds: nil,
                    targetNames: nil,
                    note: "互動已完成"
                )
            }

        } catch {
            Logger.error("❌ Failed to handle submission: \(error)")
            delegate?.submissionHandler(self, didCompleteWithError: error)
        }
    }

    // MARK: - Submission Validation

    /// 防止重複處理：已完成的玩家跳過（輪抽階段例外，仍緩存選擇數據）
    private func shouldSkipDuplicate(
        playerId: String, submission: GameSubmission, progress: GameProgress
    ) async throws -> Bool {
        guard progress.completed.contains(playerId) else { return false }

        if phase == .drafting, submission.type == .draftSelection {
            submissionCache[playerId] = submission
            Logger.gameImportant("📦 Cached late submission for \(playerId)")
        }
        Logger.gameImportant("⏭️ Player \(playerId) already completed, skipping")
        try await syncService?.clearSubmission(playerId)
        return true
    }

    /// 過濾過期的 confirmation（必須與當前階段匹配）
    private func shouldRejectStaleConfirmation(
        playerId: String, submission: GameSubmission
    ) async throws -> Bool {
        guard submission.type == .confirmation else { return false }

        let validPhases: [GamePhase] = [.factionReveal, .reveal, .scoring]
        let isValidPhase = validPhases.contains(phase)
        let isValidAction = (phase == .action && getActionStep() == .execution)

        if !isValidPhase && !isValidAction {
            Logger.gameImportant("⚠️ Ignoring stale confirmation from \(playerId) - phase=\(phase)")
            try await syncService?.clearSubmission(playerId)
            return true
        }
        return false
    }

    /// 行動執行階段的特殊路由：目標選擇和確認
    /// - Returns: true 表示已處理，false 表示需繼續一般路由
    private func routeActionExecutionSubmission(
        playerId: String, submission: GameSubmission, progress: GameProgress
    ) async throws -> Bool {
        // 目標選擇 → 執行卡牌效果
        if submission.type == .targetSelection,
           let currentSubPhase = subPhase,
           let phaseContext = makePhaseContext() {
            try await handleTargetSelection(
                playerId: playerId, submission: submission,
                subPhase: currentSubPhase, phaseContext: phaseContext, progress: progress
            )
            return true
        }

        // 確認提交
        if submission.type == .confirmation {
            let executionBeforeConfirmation = currentExecution
            // 反制牌確認
            if let pending = pendingInteraction,
               pending.type == .counterAttack,
               pending.toPlayerId == playerId {
                try await handleCounterCardConfirmation(playerId: playerId, interaction: pending)
                return true
            }

            // 一般情報確認
            Logger.gameImportant("📥 Reveal confirmation from \(playerId)")
            if let context = self.context {
                let freshProgress = context.progress
                var newProgress = freshProgress
                newProgress.markCompleted(playerId)
                try await syncService?.updateProgress(newProgress)
                if let executionBeforeConfirmation {
                    await context.updateExecutionQueueEntry(
                        matching: executionBeforeConfirmation,
                        status: .completed,
                        targetIds: nil,
                        targetNames: nil,
                        note: "玩家已確認結果"
                    )
                }
            }
            try await syncService?.clearSubmission(playerId)
            return true
        }

        return false
    }

    // MARK: - Private Helper Methods

    /// 處理目標選擇提交：執行卡牌效果，更新揭示結果
    private func handleTargetSelection(
        playerId: String,
        submission: GameSubmission,
        subPhase: ActionSubPhase,
        phaseContext: PhaseContext,
        progress: GameProgress
    ) async throws {
        guard isHost, let syncService = syncService else { return }

        guard case .target(let targetData) = submission.data,
              let targetId = targetData.targetIds.first else {
            Logger.error("❌ Invalid target submission")
            return
        }

        // 1. 獲取當前執行的卡牌資訊
        guard let execution = currentExecution else {
            Logger.error("❌ No current execution")
            return
        }

        // 🛡️ 防止重複處理：檢查這個執行是否已經處理過
        let executionKey = "\(playerId)-\(execution.cardNumber)"
        if processedExecutionKey == executionKey {
            Logger.gameImportant("⏭️ [Guard] Skipping duplicate targetSelection for execution: \(executionKey)")
            return
        }

        // 🛡️ 額外守衛：如果有 pendingInteraction，也不處理
        if pendingInteraction != nil {
            Logger.gameImportant("⏭️ [Guard] Skipping targetSelection - pendingInteraction already exists")
            return
        }

        // 標記此執行已處理
        processedExecutionKey = executionKey
        Logger.gameImportant("🎯 Target selected: \(playerId) → \(targetId) [key: \(executionKey)]")

        let secondTargetId = (targetData.targetIds.count > 1) ? targetData.targetIds[1] : nil
        Logger.gameImportant("🎯 Targets: \(targetData.targetIds.joined(separator: ", "))")
        let targetNames = targetData.targetIds.map { playerName($0) }
        
        if let execution = currentExecution {
            await context?.updateExecutionQueueEntry(
                matching: execution,
                status: .executing,
                targetIds: targetData.targetIds,
                targetNames: targetNames,
                note: "目標已鎖定"
            )
        }

        // 2. 構建卡牌並執行效果（用 execution.cardType 而非 subPhase.cardType）
        guard let cardType = NinjaCardType(rawValue: execution.cardType) else {
            Logger.error("❌ Invalid cardType: \(execution.cardType)")
            return
        }
        let card = NinjaCard(type: cardType, number: execution.cardNumber)

        guard let handler = getHandlerForCard(card) else {
            Logger.error("❌ No handler for card \(card.displayText)")
            return
        }

        let result = try await handler.executeCard(
            card: card,
            playerId: playerId,
            targetId: targetId,
            secondTargetId: secondTargetId,
            context: phaseContext
        )
        Logger.gameImportant("✅ Card effect executed: \(result.description)")

        // 記錄效果開始執行的即時日誌
        let effectLog = GameLogEntry.effectExecuting(
            actorId: playerId,
            actorName: playerName(playerId),
            targetId: targetId,
            targetName: playerName(targetId),
            card: card
        )
        try await syncService.appendLog(effectLog)

        // 3. 構建揭示資訊
        let revealedInfo = buildRevealedInfo(from: result, targetId: targetId, card: card)

        // 4. 備份 currentExecution（後續 Firebase 更新可能改變它）
        let savedCurrentExecution = currentExecution

        // 5. 根據是否有待處理互動分流處理
        if let interaction = result.pendingInteraction {
            try await handleExecutionWithInteraction(
                syncService: syncService,
                playerId: playerId,
                targetId: targetId,
                card: card,
                subPhase: subPhase,
                revealedInfo: revealedInfo,
                savedExecution: savedCurrentExecution,
                interaction: interaction
            )
            if let execution = savedCurrentExecution {
                await context?.updateExecutionQueueEntry(
                    matching: execution,
                    status: .interacting,
                    targetIds: targetData.targetIds,
                    targetNames: targetNames,
                    note: "等待互動回應"
                )
            }
        } else {
            try await handleExecutionCompletion(
                syncService: syncService,
                playerId: playerId,
                targetId: targetId,
                card: card,
                subPhase: subPhase,
                revealedInfo: revealedInfo,
                result: result
            )
            if let execution = savedCurrentExecution {
                await context?.updateExecutionQueueEntry(
                    matching: execution,
                    status: revealedInfo != nil ? .awaitingConfirmation : .completed,
                    targetIds: targetData.targetIds,
                    targetNames: targetNames,
                    note: revealedInfo != nil ? "等待玩家確認結果" : "效果已完成"
                )
            }
        }
    }

    /// 從執行結果構建 RevealedInfo（密探/隱士/上忍用）
    private func buildRevealedInfo(
        from result: ActionResult,
        targetId: String,
        card: NinjaCard
    ) -> RevealedInfo? {
        guard let revealed = result.revealedInfo else { return nil }
        let awaitingDecision = (card.type == .jonin)
        return RevealedInfo(
            targetId: targetId,
            targetName: playerName(targetId),
            faction: revealed.factionCard.map {
                RevealedInfo.FactionInfo(type: $0.faction.rawValue, number: $0.number)
            },
            cards: revealed.ninjaCard.map {
                [RevealedInfo.CardInfo(type: $0.type.rawValue, number: $0.number)]
            },
            awaitingKillDecision: awaitingDecision
        )
    }

    /// 有待處理互動時的執行流程（反制牌、搗蛋鬼確認等）
    private func handleExecutionWithInteraction(
        syncService: any GameSessionGateway,
        playerId: String,
        targetId: String,
        card: NinjaCard,
        subPhase: ActionSubPhase,
        revealedInfo: RevealedInfo?,
        savedExecution: CurrentExecution?,
        interaction: PendingInteraction
    ) async throws {
        Logger.gameImportant("⏸️ Execution paused for interaction: \(interaction.type) from \(interaction.toPlayerId)")

        // 先清除該玩家的提交，防止 Firebase 觀察器在狀態更新時重新處理
        try await syncService.clearSubmission(playerId)

        // 保留 currentExecution，供 handleReaction 使用
        let state = SyncGameState.action(
            subPhase: subPhase, step: .execution, round: round,
            currentExecution: savedExecution, revealedInfo: revealedInfo,
            pendingInteraction: interaction
        )
        try await syncService.updateState(state)

        // 記錄攻擊發動
        let logEntry = GameLogEntry.attackLaunched(
            actorId: playerId,
            actorName: playerName(playerId),
            targetId: targetId,
            targetName: playerName(targetId),
            card: card
        )
        try await syncService.appendLog(logEntry)

        // 更新進度：根據互動類型決定等待哪個玩家
        let waitingPlayer: String
        switch interaction.type {
        case .counterAttack:
            waitingPlayer = interaction.toPlayerId
        case .confirmReveal:
            waitingPlayer = interaction.fromPlayerId
        default:
            waitingPlayer = interaction.toPlayerId
        }
        let newProgress = GameProgress.requiring(waitingPlayer)
        try await syncService.updateProgress(newProgress)
    }

    /// 無待處理互動時的執行完成流程（更新狀態、記錄 Log、處理擊殺/上忍決策）
    private func handleExecutionCompletion(
        syncService: any GameSessionGateway,
        playerId: String,
        targetId: String,
        card: NinjaCard,
        subPhase: ActionSubPhase,
        revealedInfo: RevealedInfo?,
        result: ActionResult
    ) async throws {
        // 0. 保存 currentExecution（後續 state 寫入會清除它）
        let savedExecution = currentExecution

        // 1. 上忍專用：等待攻擊者決策（必須在清除 currentExecution 之前處理）
        if result.awaitingKillDecision {
            // 先清除提交、記錄 log
            try await syncService.clearSubmission(playerId)
            if let logEntry = buildExecutionLogEntry(
                playerId: playerId, targetId: targetId, card: card, result: result
            ) {
                try await syncService.appendLog(logEntry)
            }

            // 廣播：上忍正在查看目標（全體可見）
            let joninViewAnnouncement = EffectAnnouncement(
                cardType: card.type.rawValue,
                actorId: playerId,
                actorName: playerName(playerId),
                targetId: targetId,
                targetName: playerName(targetId),
                isKill: false,
                isSpare: false
            )

            try await setupJoninKillDecision(
                syncService: syncService, playerId: playerId, targetId: targetId,
                card: card, subPhase: subPhase, revealedInfo: revealedInfo,
                savedExecution: savedExecution,
                announcement: joninViewAnnouncement
            )
            return
        }

        // 2. 構建廣播公告（密探/隱士：查看效果通知全體）
        let announcement: EffectAnnouncement?
        switch card.type {
        case .spy, .hermit:
            announcement = EffectAnnouncement(
                cardType: card.type.rawValue,
                actorId: playerId,
                actorName: playerName(playerId),
                targetId: targetId,
                targetName: playerName(targetId)
            )
        default:
            announcement = nil
        }

        // 3. 更新狀態（清除 currentExecution）
        var state = SyncGameState.action(
            subPhase: subPhase, step: .execution, round: round,
            currentExecution: nil, revealedInfo: revealedInfo
        )
        state.effectAnnouncement = announcement
        try await syncService.updateState(state)

        // 3. 清除該玩家的提交
        try await syncService.clearSubmission(playerId)

        // 4. 記錄效果執行到 Firebase Log
        let logEntry = buildExecutionLogEntry(
            playerId: playerId,
            targetId: targetId,
            card: card,
            result: result
        )
        if let logEntry {
            try await syncService.appendLog(logEntry)
        }

        // 5. 處理擊殺結果
        if let kill = result.killResult {
            Logger.gameImportant("💀 Kill finalized: \(kill.targetId)")
            if kill.success {
                try await syncService.updatePlayerAlive(kill.targetId, isAlive: false)
            }
        }

        // 6. 通知完成
        if revealedInfo != nil {
            // 密探/隱士有揭示資訊，需要等玩家確認
            let newProgress = GameProgress.requiring(playerId)
            try await syncService.updateProgress(newProgress)
            Logger.gameImportant("👁️ Execution complete for \(playerId), awaiting confirmation")
        } else {
            let newProgress = GameProgress.alreadyCompleted(playerId)
            try await syncService.updateProgress(newProgress)
            Logger.gameImportant("👁️ Execution complete for \(playerId)")
        }
    }

    /// 上忍擊殺決策：建立 PendingInteraction 並暫停等待攻擊者決策
    private func setupJoninKillDecision(
        syncService: any GameSessionGateway, playerId: String, targetId: String,
        card: NinjaCard, subPhase: ActionSubPhase, revealedInfo: RevealedInfo?,
        savedExecution: CurrentExecution?,
        announcement: EffectAnnouncement? = nil
    ) async throws {
        let interaction = PendingInteraction(
            type: .killDecision,
            fromPlayerId: playerId,
            toPlayerId: targetId,
            data: [
                "cardType": card.type.rawValue,
                "cardNumber": String(card.number)
            ]
        )

        var joninState = SyncGameState.action(
            subPhase: subPhase, step: .execution, round: round,
            currentExecution: savedExecution, revealedInfo: revealedInfo,
            pendingInteraction: interaction
        )
        joninState.effectAnnouncement = announcement
        try await syncService.updateState(joninState)

        let newProgress = GameProgress.requiring(playerId)
        try await syncService.updateProgress(newProgress)
        Logger.gameImportant("👑 Jonin awaiting kill decision from \(playerId)")
    }

    /// 根據卡牌類型構建對應的 Log Entry
    private func buildExecutionLogEntry(
        playerId: String,
        targetId: String,
        card: NinjaCard,
        result: ActionResult
    ) -> GameLogEntry? {
        let actorName = playerName(playerId)
        let targetDisplayName = playerName(targetId)
        let revealedFaction = result.revealedInfo?.factionCard?.asPlayerFaction
        let revealedNinjaCard = result.revealedInfo?.ninjaCard

        switch card.type {
        case .spy:
            return .factionViewed(
                actorId: playerId,
                actorName: actorName,
                targetId: targetId,
                targetName: targetDisplayName,
                card: card,
                revealedFaction: revealedFaction
            )
        case .hermit:
            return .hermitViewed(
                actorId: playerId,
                actorName: actorName,
                targetId: targetId,
                targetName: targetDisplayName,
                card: card,
                revealedFaction: revealedFaction,
                revealedNinjaCard: revealedNinjaCard
            )
        case .blindAssassin, .jonin:
            return .attackLaunched(
                actorId: playerId,
                actorName: actorName,
                targetId: targetId,
                targetName: targetDisplayName,
                card: card
            )
        case .trickster:
            // 騙徒效果已在 TricksterExecutor / ActionSubPhaseHandler 寫入細節 log，
            // 這裡避免重複追加摘要，尤其避免舊 placeholder 文案。
            return nil
        case .mastermind, .martyr, .reflector:
            // 被動/反制牌理論上不走此路徑；若誤入，記錄通用完成訊息
            return GameLogEntry(
                type: .cardExecuted,
                actorId: playerId,
                actorName: actorName,
                cardType: card.type,
                cardNumber: card.number,
                publicMessage: result.description,
                isHighlight: false
            )
        }
    }

    /// 處理反制牌確認（被攻擊者確認，Mock 玩家總是選擇不使用反制牌）
    func handleCounterCardConfirmation(
        playerId: String,
        interaction: PendingInteraction
    ) async throws {
        guard isHost, let syncService = syncService else { return }
        let savedExecution = currentExecution

        Logger.gameImportant("🤖 [Counter] Mock player \(playerId) auto-confirming death (no counter used)")

        let attackerId = interaction.fromPlayerId
        let targetId = interaction.toPlayerId

        let attackerName = playerName(attackerId)
        let targetName = playerName(targetId)

        // Mock 玩家選擇不使用反制牌，直接死亡
        try await syncService.killPlayer(targetId)

        // 記錄擊殺 Log
        let killedLog = GameLogEntry.playerKilled(
            actorId: attackerId,
            actorName: attackerName,
            targetId: targetId,
            targetName: targetName
        )
        try await syncService.appendLog(killedLog)

        // 清除 pendingInteraction
        try await syncService.setPendingInteraction(nil)

        // 清除提交
        try await syncService.clearSubmission(playerId)

        // 更新進度（這會觸發 advanceToNextCard）
        guard let context = context else { return }
        var newProgress = context.progress
        newProgress.markCompleted(playerId)
        try await syncService.updateProgress(newProgress)
        
        if let execution = savedExecution {
            await context.updateExecutionQueueEntry(
                matching: execution,
                status: .completed,
                targetIds: [targetId],
                targetNames: [targetName],
                note: "攻擊結算完成"
            )
        }

        Logger.gameImportant("💀 [Counter] Mock player \(targetId) killed")
    }

    /// 處理還施僧確認（攻擊者確認死亡，Host 端處理）
    func handleReflectorConfirmation(attackerId: String) async throws {
        guard isHost, let syncService = syncService else { return }
        let savedExecution = currentExecution

        Logger.gameImportant("🪞 [Counter] Processing reflector confirmation for attacker \(attackerId)")

        let attackerName = playerName(attackerId)

        // 執行攻擊者死亡
        try await syncService.killPlayer(attackerId)

        // 記錄反擊 Log（還施僧反制，含牌類型）
        // 找到使用還施僧的玩家（目前佈局中，反擊方 = pendingInteraction.toPlayerId）
        if let pending = pendingInteraction {
            let counterLog = GameLogEntry.counterCardUsed(
                actorId: pending.toPlayerId,
                actorName: playerName(pending.toPlayerId),
                attackerId: attackerId,
                attackerName: attackerName,
                counterType: .reflector
            )
            try await syncService.appendLog(counterLog)
        }

        // 記錄攻擊者死亡 Log
        let reflectorLog = GameLogEntry.playerKilled(
            actorId: attackerId,
            actorName: "還施僧",
            targetId: attackerId,
            targetName: attackerName
        )
        try await syncService.appendLog(reflectorLog)

        // 清除 pendingInteraction
        try await syncService.setPendingInteraction(nil)

        // 更新進度
        guard let context = context else { return }
        var newProgress = context.progress
        newProgress.markCompleted(attackerId)
        try await syncService.updateProgress(newProgress)
        
        if let execution = savedExecution {
            await context.updateExecutionQueueEntry(
                matching: execution,
                status: .completed,
                targetIds: [attackerId],
                targetNames: [attackerName],
                note: "反制結算完成"
            )
        }

        Logger.gameImportant("💀 [Counter] Attacker \(attackerId) killed by Reflector")
    }

    // MARK: - Name Lookup

    private func playerName(_ id: String) -> String {
        players.first { $0.id == id }?.displayName ?? "Unknown"
    }

    // MARK: - Context Helper Methods

    /// 獲取 ActionStep
    private func getActionStep() -> ActionStep? {
        return context?.step
    }

    /// 獲取當前階段處理器
    private func getCurrentPhaseHandler() -> (any GamePhaseProtocol)? {
        return context?.getCurrentPhaseHandler()
    }

    /// 獲取子階段處理器
    private func getSubPhaseHandler(for subPhase: ActionSubPhase) -> ActionSubPhaseHandler? {
        return context?.getSubPhaseHandler(for: subPhase)
    }

    /// 用 card.type 查找對應 handler
    private func getHandlerForCard(_ card: NinjaCard) -> ActionSubPhaseHandler? {
        return context?.getHandlerForCard(card)
    }

    /// 建立 PhaseContext（含 currentExecution 供 Handler 使用）
    private func makePhaseContext() -> PhaseContext? {
        guard var ctx = context?.makePhaseContext() else { return nil }
        ctx.currentExecution = currentExecution
        return ctx
    }
}
