//
//  GameViewModel.swift
//  NinjaNight
//
//  狀態同步架構 - 遊戲 ViewModel
//  觀察遊戲狀態變化，驅動 UI 更新
//

import Foundation
import SwiftUI
import Combine

// MARK: - GameViewModel

@MainActor
final class GameViewModel: ObservableObject {

    // MARK: - Published State (UI 綁定)
    
    /// 遊戲階段
    @Published var phase: GamePhase = .waiting
    
    /// 行動子階段（action 階段時）
    @Published var subPhase: ActionSubPhase?
    
    /// 行動步驟（選牌/執行）
    @Published var step: ActionStep?
    
    /// 當前執行的卡牌資訊
    @Published var currentExecution: CurrentExecution?
    
    /// 同步的完整執行佇列（非 Host 從 Firebase 觀察）
    @Published var syncedExecutionQueue: [ExecutionQueueEntry] = []
    
    /// 當前輪數
    @Published var round: Int = 0
    
    /// 遊戲進度
    @Published var progress: GameProgress = GameProgress()
    
    /// 我的手牌
    @Published var myHand: [NinjaCard] = []
    
    /// 我的陣營
    @Published var myFaction: PlayerFaction?
    
    /// 所有玩家（公開資訊）
    @Published var players: [Player] = []
    
    /// 單局結算結果
    @Published var roundResult: RoundResult?
    
    /// 最終勝利者 ID 列表
    @Published var finalWinners: [String]?
    
    // 勝利檢查彈窗狀態
    @Published var showVictoryCheckPopup = false
    @Published var victoryCheckCountdown = AppConfigStore.shared.victoryCheckCountdown
    
    // MARK: - Computed Properties
    
    /// 最終勝利者的顯示名稱列表
    var finalWinnerNames: [String] {
        guard let winners = finalWinners else { return [] }
        return players.filter { winners.contains($0.id) }.map { $0.displayName }
    }
    
    /// 待顯示的榮譽標記獲取事件（殉道者反制等）
    @Published var pendingTokenAwardEvents: [HonorTokenAwardEvent] = []
    
    /// 我的榮譽標記列表
    @Published var myTokens: [HonorToken] = []
    
    /// 我的榮譽標記總分
    var myTokenScore: Int {
        myTokens.map { $0.value.rawValue }.reduce(0, +)
    }
    
    /// 本輪抽到的標記（用於觸發 overlay）
    @Published var drawnTokens: [String: HonorToken] = [:]
    
    /// 所有玩家的榮譽標記數量（公開資訊）
    @Published var playerTokenCounts: [String: Int] = [:]
    
    /// 是否顯示我的標記詳情 Sheet
    @Published var showMyTokensSheet: Bool = false
    
    /// 揭示的資訊（密探/隱士效果結果）
    @Published var revealedInfo: RevealedInfo?

    /// 揭示結果確認是否就緒（防止目標選擇 → 確認按鈕的手勢穿透）
    @Published var isRevealConfirmationReady = false

    /// 已提交目標選擇（防止提交後 → Host 處理前的 UI 空窗期再次顯示目標選擇）
    @Published var hasSubmittedTarget = false
    
    /// 已公開流派的玩家 ID（騙徒3號等效果）
    @Published var revealedFactionPlayerIds: Set<String> = []
    
    /// 待處理的互動
    @Published var pendingInteraction: PendingInteraction?

    /// 效果廣播公告（全體玩家可見的動畫通知）
    @Published var effectAnnouncement: EffectAnnouncement?
    
    /// 錯誤訊息
    @Published var errorMessage: String?
    
    /// 是否載入中
    @Published var isLoading: Bool = false

    /// 與 Realtime Database 的連線狀態（遊戲內）
    @Published var connectionState: GameConnectionState = .unknown

    /// 離線提交佇列筆數
    @Published var queuedSubmissionCount: Int = 0
    
    /// 選中的手牌索引（輪抽階段單選）
    @Published var selectedCardIndex: Int?
    
    /// 選中的手牌索引（行動階段多選）
    @Published var selectedCardIndices: Set<Int> = []
    
    /// 公開玩家資料（從 Firebase 同步）
    @Published var publicPlayers: [String: PublicPlayerData] = [:]
    
    /// 目標的榮譽標記（靈魂商販用）
    @Published var targetHonorTokens: [HonorToken] = []

    /// 玩家 Presence（供 Host 判斷斷線接管）
    @Published var playerPresences: [String: PlayerPresence] = [:]

    /// Host 斷線接管提示
    @Published var disconnectedTakeoverAlert: DisconnectedTakeoverAlert?

    /// 目前有效 Host（由 RTDB hostControl 同步）
    @Published var activeHostId: String?

    /// 回合參與狀態（支援接管/隔離/觀戰）
    @Published var roundParticipationStates: [String: RoundParticipationState] = [:]
    
    /// 各玩家手牌數量（用於 GameTableView 顯示）
    var playerHandCounts: [String: Int] {
        publicPlayers.mapValues { $0.handCount }
    }

    /// 各玩家榮譽標記數量（用於 GameTableView 顯示）
    var playerHonorTokens: [String: Int] {
        publicPlayers.mapValues { $0.honorTokenCount }
    }

    /// 被百變者選為目標的玩家 ID 集合（用於 GameTableView 顯示 🔄 標記）
    var shapeshifterTargetedPlayerIds: Set<String> {
        Set(publicPlayers.filter { $0.value.shapeshifterTargeted }.keys)
    }
    
    /// 選中的目標玩家 ID 集合
    @Published var selectedTargetIds: Set<String> = []
    
    /// 相容舊屬性（返回第一個）
    var selectedTargetId: String? { selectedTargetIds.first }
    
    // MARK: - Dependencies
    
    let gameId: String
    let playerId: String
    @Published var isHost: Bool
    let preparedSession: any GameSessionProtocol
    var gameSession: (any GameSessionProtocol)?
    var syncService: (any GameSessionGateway)? { gameSession?.gateway }
    var cancellables = Set<AnyCancellable>()
    
    /// 遊戲日誌服務
    let gameLogService: GameLogService

    /// 🛡️ 已處理的執行鍵值（委託給 SubmissionHandler 管理）
    private var processedExecutionKey: String? {
        get { submissionHandler.processedExecutionKey }
        set { submissionHandler.processedExecutionKey = newValue }
    }
    
    // MARK: - Extracted Services (Phase 1 重構)
    
    /// 遊戲狀態處理器（擁有 GameStateManager + GameStateApplicator）
    let gameStateHandler: GameStateHandler
    
    /// 反制牌服務
    private(set) var counterCardService: CounterCardService
    
    /// allPlayers：PresenceCoordinatorContext 相容橋接，直接代理 players
    var allPlayers: [Player] {
        get { players }
        set { players = newValue }
    }
    
    /// 計分 UseCase
    var roundScoringUseCase: (any RoundScoringUseCaseProtocol)? { gameSession?.roundScoringUseCase }

    /// 卡牌行動處理器
    let cardActionHandler: CardActionHandler
    
    /// 提交處理器
    let submissionHandler: SubmissionHandler

    /// 行動執行管理器
    let actionExecutionManager: ActionExecutionManager

    /// 階段轉換協調器
    private let phaseTransitionCoordinator: PhaseTransitionCoordinator

    /// 互動處理器
    let interactionHandler: InteractionHandler

    /// 連線協調器（/.info/connected + 重連重同步）
    let connectionCoordinator: any ConnectionCoordinating

    /// 榮譽標記彈窗事件產生（殉道者 / 揭示回合勝者去重）
    let tokenAwardHandler: HonorTokenAwardHandler

    /// 摘要日誌去重寫入（Reveal / Scoring / Finished）
    let summaryLogger: GameSummaryLogger

/// Host 控制流訂閱器（hostControlStream → 角色變化 callback）
    let hostControlObserver: HostControlObserver

    /// 玩家提交服務（submitToFirebase boilerplate + 各 submit* 方法）
    let submissionService: GameSubmissionService

    /// 榮譽標記刷新服務（refreshMyTokens / refreshPlayerTokenCounts / refreshAllTokenData）
    let tokenRefreshService: HonorTokenRefreshService

    /// 公開玩家列表供 View 使用（直接返回 players，確保即時同步）
    var allPlayersPublic: [Player] { players }
    
    /// 存活玩家列表（用於選牌等需要參與的階段）
    private var alivePlayers: [Player] {
        players.filter { $0.isAlive }
    }

    /// 本回合參與玩家（active + mockControlled）
    var roundParticipantPlayers: [Player] {
        players.filter { isRoundParticipant($0.id) }
    }

    var roundParticipantIds: [String] {
        roundParticipantPlayers.map(\.id)
    }
    
    /// 當前效果的合法目標（使用 TargetValidator）
    var validTargetsForCurrentEffect: [Player] {
        cardActionHandler.validTargets
    }
    
    /// 當前行動的目標需求（UI 用）
    var currentTargetRequirement: TargetRequirement {
        guard let execution = currentExecution,
              let cardType = NinjaCardType(rawValue: execution.cardType) else { return .none }

        // 用 card.type 查找 handler，不依賴 subPhase
        let card = NinjaCard(type: cardType, number: execution.cardNumber)
        guard let handler = getHandlerForCard(card) else { return .none }
        return handler.getTargetRequirement(for: card)
    }
    
    /// 執行佇列（Host 用於行動階段的卡牌執行順序）
    /// 執行佇列（轉發到 ActionExecutionManager）
    private var executionQueue: [(playerId: String, card: NinjaCard)] {
        get { actionExecutionManager.executionQueue }
        set { actionExecutionManager.executionQueue = newValue }
    }

    /// 提交緩存（委託給 SubmissionHandler 管理）
    private var submissionCache: [String: GameSubmission] {
        get { submissionHandler.submissionCache }
        set { submissionHandler.submissionCache = newValue }
    }
    
    /// 防止重複計分的標誌（每回合重置）
    private var scoringProcessedForRound: Int = 0
    
    /// Mock 玩家自動提交協調器
    let mockPlayerCoordinator: MockPlayerCoordinator

    /// Host 階段協調器（phaseHandlers / subPhaseHandlers / executingPhases）
    let hostPhaseCoordinator: HostPhaseCoordinator

    /// Presence 觀察 + 斷線接管協調器（擁有 presenceEventHandler + takeoverCoordinator）
    let presenceCoordinator: PresenceCoordinator

/// 創建當前階段的上下文（syncService 尚未就緒時回傳 nil）
    private func makePhaseContextIfReady() -> PhaseContext? {
        guard syncService != nil else { return nil }
        return makePhaseContext()
    }
    
    // MARK: - Initialization
    
    init(
        gameId: String,
        playerId: String,
        isHost: Bool,
        players: [Player],
        preparedRuntime: PreparedGameSessionRuntime,
        services: GameViewModelServices
    ) {
        self.gameId = gameId
        self.playerId = playerId
        self.isHost = isHost
        self.preparedSession = preparedRuntime.session
        self.players = players
        self.gameLogService = services.gameLogService
        self.tokenAwardHandler = preparedRuntime.runtimeDependencies.tokenAwardHandler
        self.gameStateHandler = preparedRuntime.runtimeDependencies.gameStateHandler
        self.counterCardService = services.counterCardService
        self.cardActionHandler = preparedRuntime.runtimeDependencies.cardActionHandler
        self.submissionHandler = preparedRuntime.runtimeDependencies.submissionHandler
        self.actionExecutionManager = preparedRuntime.runtimeDependencies.actionExecutionManager
        self.phaseTransitionCoordinator = preparedRuntime.runtimeDependencies.phaseTransitionCoordinator
        self.interactionHandler = preparedRuntime.runtimeDependencies.interactionHandler
        self.connectionCoordinator = services.connectionCoordinator
        self.summaryLogger = preparedRuntime.runtimeDependencies.summaryLogger
        self.hostControlObserver = preparedRuntime.runtimeDependencies.hostControlObserver
        self.submissionService = preparedRuntime.runtimeDependencies.submissionService
        self.tokenRefreshService = preparedRuntime.runtimeDependencies.tokenRefreshService
        self.mockPlayerCoordinator = preparedRuntime.runtimeDependencies.mockPlayerCoordinator
        self.hostPhaseCoordinator = preparedRuntime.runtimeDependencies.hostPhaseCoordinator
        self.presenceCoordinator = preparedRuntime.runtimeDependencies.presenceCoordinator
        self.roundParticipationStates = Dictionary(
            uniqueKeysWithValues: players.map { ($0.id, RoundParticipationState(mode: .active, isolationRoundsRemaining: 0)) }
        )
        self.activeHostId = players.first(where: { $0.isHost })?.id ?? (isHost ? playerId : nil)
        
        // 設置 Handler Context
        self.cardActionHandler.setContext(self)
        self.cardActionHandler.setDelegate(self)
        self.submissionHandler.setContext(self)
        self.submissionHandler.setDelegate(self)
        self.actionExecutionManager.setContext(self)
        self.actionExecutionManager.setDelegate(self)
        self.phaseTransitionCoordinator.setContext(self)
        self.phaseTransitionCoordinator.setDelegate(self)
        self.interactionHandler.setContext(self)
        self.interactionHandler.setDelegate(self)
        self.submissionService.setContext(self)
        self.submissionService.onError = { [weak self] error in self?.handleError(error) }

        self.mockPlayerCoordinator.setContext(self)
        self.mockPlayerCoordinator.setDelegate(self)
        self.mockPlayerCoordinator.initializeMockPlayers(players: players)
        self.presenceCoordinator.setContext(self)
        
        // 設置 Service 訂閱
        setupServiceSubscriptions()
        
        Logger.gameImportant("🎮 GameViewModel initialized (host: \(isHost), playerId: \(playerId))")
    }
    
    /// 設置 Service 的 Combine 訂閱
    private func setupServiceSubscriptions() {
        // 訂閱 CounterCardService 的殉道者標記事件
        counterCardService.$pendingMartyrAwardEvents
            .receive(on: RunLoop.main)
            .sink { [weak self] events in
                // 同步更新 GameViewModel 的 pendingTokenAwardEvents
                if !events.isEmpty {
                    self?.pendingTokenAwardEvents = events
                }
            }
            .store(in: &cancellables)
        
    }
    
    // MARK: - GameObserverUseCase Event Handling

    @MainActor
    func handleObserverEvent(_ event: GameObserverEvent) {
        switch event {
        case .stateChanged(let state):
            handleStateChange(state)
        case .progressChanged(let progress):
            self.progress = progress
            Logger.game("📊 Progress: \(progress.completed.count)/\(progress.required.count)")
            if isHost {
                if progress.isAllCompleted {
                    Task { await handleAllPlayersCompleted() }
                } else {
                    Task { await mockPlayerCoordinator.triggerAutoSubmit() }
                }
            }
        case .handChanged(let hand):
            myHand = hand
            Logger.game("🎴 Hand updated: \(hand.count) cards")
        case .executionQueueChanged(let entries):
            syncedExecutionQueue = entries
        case .logAppended(let entry):
            gameLogService.append(entry)
        case .outboxCountChanged(let count):
            queuedSubmissionCount = count
        }
    }

    // MARK: - State Handling

    private func handleStateChange(_ state: SyncGameState) {
        let result = gameStateHandler.process(newState: state, snapshot: makeStateSnapshot())
        applyStateResult(result, state: state)
    }

    private func makeStateSnapshot() -> GameStateSnapshot {
        GameStateSnapshot(
            phase: phase,
            subPhase: subPhase,
            step: step,
            round: round,
            currentExecution: currentExecution,
            revealedInfo: revealedInfo,
            effectAnnouncement: effectAnnouncement,
            isHost: isHost,
            localPlayerId: playerId,
            currentPlayerName: currentPlayer?.displayName ?? "你",
            roundParticipationStates: roundParticipationStates,
            allPlayerIds: players.map(\.id)
        )
    }

    private func applyStateResult(_ result: StateApplicationResult, state: SyncGameState) {
        // 1. 基本狀態欄位
        phase = result.phase
        subPhase = result.subPhase
        step = result.step
        round = result.round
        currentExecution = result.currentExecution
        if result.resetSubmittedTarget { hasSubmittedTarget = false }

        // 2. revealedInfo + 確認按鈕延遲邏輯
        revealedInfo = result.revealedInfo
        if result.scheduleRevealConfirmationEnable {
            isRevealConfirmationReady = false
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 300_000_000) // 0.3s
                self.isRevealConfirmationReady = true
            }
        } else if result.disableRevealConfirmation {
            isRevealConfirmationReady = false
        }

        // 3. 其他狀態欄位
        pendingInteraction = result.pendingInteraction
        if let update = result.effectAnnouncementUpdate { effectAnnouncement = update }
        roundResult = result.roundResult
        finalWinners = result.finalWinners
        roundParticipationStates = result.roundParticipationStates
        syncTemporaryMockAutomationWithParticipationStates()

        // 4. 榮譽標記事件
        if let event = result.martyrTokenEvent { pendingTokenAwardEvents = [event] }
        if let tokens = result.drawnTokens { drawnTokens = tokens }
        if let event = result.drawnTokenAwardEvent { pendingTokenAwardEvents = [event] }

        // 5. 選取狀態清除
        if result.clearSelections {
            selectedCardIndex = nil
            selectedCardIndices.removeAll()
            selectedTargetIds.removeAll()
        }

        // 6. 階段變化 or 勝利檢查彈窗
        if result.phaseChanged {
            gameLogService.logPhaseEnded(result.oldPhase.displayName)
            handlePhaseChanged(to: state)
        } else if result.showVictoryCheck {
            showVictoryCheckPopup = true
            victoryCheckCountdown = AppConfigStore.shared.victoryCheckCountdown
        }

        // 7. 互動路由
        if let interaction = result.interactionToHandle {
            interactionHandler.handleIncomingInteraction(
                interaction,
                publicPlayers: publicPlayers,
                advanceToNextCard: { [weak self] in
                    guard let self, let svc = self.syncService else { return }
                    try await self.advanceToNextCard(syncService: svc)
                }
            )
        }
    }
    

    /// 階段變更時的 Host 邏輯與自動推進
    private func handlePhaseChanged(to state: SyncGameState) {
        Logger.gameImportant("📍 Phase changed: → \(state.phase)")

        // 重置彈窗顯示
        showVictoryCheckPopup = false
        
        if state.phase == .reveal {
            summaryLogger.appendRevealSummaryIfNeeded(state: state, players: players, to: gameLogService)
        }

        if state.phase == .scoring {
            summaryLogger.appendScoringSummaryIfNeeded(state: state, players: players, to: gameLogService)
        }

        if state.phase == .finished {
            summaryLogger.appendFinishedSummaryIfNeeded(state: state, players: players, currentRound: round, to: gameLogService)
            if isHost {
                Task { await hostPhaseCoordinator.handleFinished(gameId: gameId) }
            }
        }

        // Host onPhaseStart + auto-advance
        if isHost, let ctx = makePhaseContextIfReady() {
            hostPhaseCoordinator.handlePhaseStarted(
                phase: state.phase,
                context: ctx,
                roundParticipantPlayers: roundParticipantPlayers,
                onAutoAdvance: { await self.handleAllPlayersCompleted() },
                onMockAutoSubmit: { handler, ctx in
                    await self.mockPlayerCoordinator.triggerAutoSubmitForPhase(handler: handler, context: ctx)
                }
            )
        }
    }
    
    func postponeDisconnectedTakeoverPrompt() {
        presenceCoordinator.postponeDisconnectedTakeoverPrompt()
    }

    func confirmDisconnectedPlayerTakeover(playerId targetId: String) {
        presenceCoordinator.confirmDisconnectedPlayerTakeover(
            targetId: targetId,
            onTriggerAutoSubmit: { [weak self] id in self?.triggerTakeoverAutoSubmit(for: id) }
        )
    }

    private func triggerTakeoverAutoSubmit(for targetId: String) {
        Task { @MainActor [weak self] in
            guard let self else { return }

            // 先走既有自動提交流程（依 progress.waiting / pendingInteraction 決定）
            await self.mockPlayerCoordinator.triggerAutoSubmit()

            // 保險機制：若短時間後該玩家仍在 waiting，補觸發一次自動提交
            // 注意：action/execution 不能退回 handler.autoSubmitForMockPlayer，否則會送錯 submission type
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard self.mockPlayerCoordinator.isAutomatedPlayer(targetId),
                  self.progress.waiting.contains(targetId) else {
                return
            }

            if self.phase == .action, self.step == .execution {
                await self.mockPlayerCoordinator.triggerAutoSubmit()
                return
            }

            guard let handler = self.hostPhaseCoordinator.handler(for: self.phase, subPhase: self.subPhase),
                  let context = self.makePhaseContextIfReady() else {
                return
            }

            do {
                try await handler.autoSubmitForMockPlayer(playerId: targetId, context: context)
                Logger.gameImportant("🤖 [Takeover] Forced auto-submit for \(targetId) in \(self.phase)")
            } catch {
                Logger.error("❌ [Takeover] Forced auto-submit failed for \(targetId): \(error)")
            }
        }
    }

    func participationMode(for id: String) -> RoundParticipationMode {
        roundParticipationStates[id]?.mode ?? .active
    }

    func isRoundParticipant(_ id: String) -> Bool {
        RoundParticipationPolicy.isRoundParticipant(mode: participationMode(for: id))
    }

    func canLocalPlayerSubmit() -> Bool {
        !isObserverOnlyForCurrentRound
    }

    private func syncTemporaryMockAutomationWithParticipationStates() {
        guard isHost else { return }
        presenceCoordinator.syncMockAutomation(with: roundParticipationStates)
    }

    // MARK: - Phase Synchronization Helpers
    
    func handleAllPlayersCompleted() async {
        await phaseTransitionCoordinator.handleAllPlayersCompleted(
            executingPhases: hostPhaseCoordinator.executingPhases,
            submissionCache: submissionCache,
            submissionCacheUpdater: { [weak self] in
                self?.submissionCache.removeAll()
            },
            processedExecutionKeyUpdater: { [weak self] newValue in
                self?.processedExecutionKey = newValue
            },
            startExecution: { [weak self] subPhase in
                guard let self = self, let syncService = self.syncService else { return }
                try await self.startExecution(for: subPhase, syncService: syncService)
            },
            advanceToNextCard: { [weak self] in
                guard let self = self, let syncService = self.syncService else { return }
                try await self.advanceToNextCard(syncService: syncService)
            }
        )
    }
    
    private func getPlayersWithCard(_ cardType: NinjaCardType) -> [String] {
        return phaseTransitionCoordinator.getPlayersWithCard(cardType)
    }

    /// 勝利檢查彈窗結束後的處理（僅 Host 觸發）
    func proceedAfterVictoryCheck() {
        guard isHost else { return }

        Task {
            do {
                try await phaseTransitionCoordinator.proceedAfterVictoryCheck(
                    finalWinners: finalWinners,
                    showVictoryCheckPopupUpdater: { [weak self] value in
                        self?.showVictoryCheckPopup = value
                    }
                )
            } catch {
                Logger.error("❌ Failed to proceed after victory check: \(error)")
            }
        }
    }

    /// 輪數顯示階段倒數結束（僅 Host 觸發）
    func roundIntroTimeUp() {
        guard isHost, phase == .roundIntro else { return }

        Task {
            do {
                try await phaseTransitionCoordinator.roundIntroTimeUp()
            } catch {
                Logger.error("❌ Failed to advance from round intro: \(error)")
            }
        }
    }

    /// 獲取當前遊戲的流派設置數量
    func getFactionCounts() -> (lotus: Int, crane: Int, ronin: Int) {
        return phaseTransitionCoordinator.getFactionCounts()
    }
    
    
    // MARK: - Action Phase Execution

    /// 開始執行階段：委派給 ActionExecutionManager
    private func startExecution(for subPhase: ActionSubPhase, syncService: any GameSessionGateway) async throws {
        // 設置計分依賴，確保所有執行路徑都能存取
        actionExecutionManager.setScoringDependencies(
            scoringProcessedForRound: scoringProcessedForRound,
            calculateRoundScoring: { [weak self] in
                guard let self = self else {
                    throw GameSyncError.invalidState("GameViewModel context lost during scoring calculation")
                }
                return try await self.calculateRoundScoring()
            }
        )
        try await actionExecutionManager.startExecution(
            for: subPhase,
            submissionCache: submissionCache,
            processedExecutionKeyUpdater: { [weak self] newValue in
                self?.processedExecutionKey = newValue
            }
        )
    }
    
    /// 執行下一張牌：委派給 ActionExecutionManager
    private func advanceToNextCard(syncService: any GameSessionGateway) async throws {
        try await actionExecutionManager.advanceToNextCard(
            processedExecutionKeyUpdater: { [weak self] newValue in
                self?.processedExecutionKey = newValue
            }
        )
    }
    
    

    // MARK: - Round Scoring Calculation
    
    /// 計算本局結算結果（在上忍階段結束後、進入 Reveal 前執行）
    /// 包含：勝負判定、首腦檢查、榮譽標記發放、最終勝利檢查
    private func calculateRoundScoring() async throws -> ScoringResult {
        guard let useCase = roundScoringUseCase else {
            throw GameError.syncError
        }
        return try await useCase.calculateRoundScoring(players: players)
    }
    
}
