//
//  GameViewModelIntegrationTests.swift
//  NinjaNightTests
//
//  GameViewModel 整合測試 — Step 10
//
//  測試策略：
//    - 不啟動 Firebase（不呼叫 start()）
//    - 注入 MockGameSyncService 模擬後端事件
//    - 直接呼叫 handleObserverEvent() 驅動狀態管道
//    - 驗證多層元件協作後 @Published 屬性的最終狀態
//
//  涵蓋：
//    1. Observer 事件傳播 → @Published 屬性更新
//    2. 階段轉換連鎖效果（選取清除、彈窗重置）
//    3. 計算屬性集成（needsMyAction、phaseTitle、executionPhaseState）
//    4. Progress 邏輯（Host 觸發 / 非 Host 不觸發）
//    5. 互動狀態路由（pendingInteraction → interactionHandler）
//    6. 停止後狀態歸零
//

import XCTest
@testable import NinjaNight

@MainActor
final class GameViewModelIntegrationTests: XCTestCase {

    // MARK: - SUT & Doubles

    private var sut: GameViewModel!
    private var mock: MockGameSyncService!

    // MARK: - Setup

    override func setUp() async throws {
        try await super.setUp()
        mock = MockGameSyncService()
        sut = makeVM(isHost: false)
    }

    override func tearDown() async throws {
        sut = nil
        mock = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func makeVM(
        isHost: Bool = false,
        playerCount: Int = 4
    ) -> GameViewModel {
        let playerId = "p1"
        let players = (1...playerCount).map { i in
            Player(
                id: "p\(i)", userId: "u\(i)", displayName: "Player \(i)",
                isHost: i == 1,
                isReady: true,
                factionCard: FactionCard(faction: i % 2 == 0 ? .crane : .lotus, number: i),
                hand: [], isAlive: true, honorPoints: 0, status: .waiting
            )
        }
        let facade = TestGameSessionFacade(gateway: mock)
        let preparedRuntime = facade.prepareRuntime(
            gameId: "game_test",
            playerId: playerId,
            isHost: isHost
        )
        let viewModel = GameViewModel(
            gameId: "game_test",
            playerId: playerId,
            isHost: isHost,
            players: players,
            preparedRuntime: preparedRuntime,
            services: GameViewModelServices(
                gameLogService: GameLogService(),
                counterCardService: CounterCardService(playerId: playerId),
                connectionCoordinator: TestConnectionCoordinator()
            )
        )
        let session = preparedRuntime.session
        TestSessionRetainer.shared.retain(session)
        viewModel.gameSession = session
        return viewModel
    }

    private func makeHostVM() -> GameViewModel {
        makeVM(isHost: true)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 1: Observer 事件 → @Published 屬性傳播
    // ─────────────────────────────────────────────────────────────────

    func test_observerEvent_handChanged_updatesMyHand() {
        let cards = [NinjaCard(type: .spy, number: 1), NinjaCard(type: .jonin, number: 2)]
        sut.handleObserverEvent(.handChanged(cards))
        XCTAssertEqual(sut.myHand.count, 2)
        XCTAssertEqual(sut.myHand[0].type, .spy)
    }

    func test_observerEvent_outboxCountChanged_updatesQueuedSubmissionCount() {
        sut.handleObserverEvent(.outboxCountChanged(3))
        XCTAssertEqual(sut.queuedSubmissionCount, 3)
    }

    func test_observerEvent_executionQueueChanged_updatesSyncedQueue() {
        let entry = ExecutionQueueEntry(playerId: "p1", cardId: UUID().uuidString, cardType: "jonin", cardNumber: 2)
        sut.handleObserverEvent(.executionQueueChanged([entry]))
        XCTAssertEqual(sut.syncedExecutionQueue.count, 1)
        XCTAssertEqual(sut.syncedExecutionQueue.first?.playerId, "p1")
    }

    func test_observerEvent_progressChanged_updatesProgress() {
        let progress = GameProgress(required: ["p1", "p2"], completed: ["p1"])
        sut.handleObserverEvent(.progressChanged(progress))
        XCTAssertEqual(sut.progress.required, ["p1", "p2"])
        XCTAssertEqual(sut.progress.completed, ["p1"])
    }

    func test_observerEvent_stateChanged_updatesPhaseAndRound() {
        let state = SyncGameState.factionReveal(round: 2)
        sut.handleObserverEvent(.stateChanged(state))
        XCTAssertEqual(sut.phase, .factionReveal)
        XCTAssertEqual(sut.round, 2)
    }

    func test_observerEvent_stateChanged_action_updatesSubPhase() {
        let state = SyncGameState.action(subPhase: .spy, round: 1)
        sut.handleObserverEvent(.stateChanged(state))
        XCTAssertEqual(sut.phase, .action)
        XCTAssertEqual(sut.subPhase, .spy)
    }

    func test_observerEvent_stateChanged_pendingInteraction_propagates() {
        let interaction = PendingInteraction(
            type: .counterAttack,
            fromPlayerId: "p2",
            toPlayerId: "p1",
            data: ["attackerCardType": "jonin"]
        )
        var state = SyncGameState.action(subPhase: .jonin, step: .execution, round: 1)
        state.pendingInteraction = interaction
        sut.handleObserverEvent(.stateChanged(state))
        XCTAssertNotNil(sut.pendingInteraction)
        XCTAssertEqual(sut.pendingInteraction?.type, .counterAttack)
    }

    func test_observerEvent_stateChanged_currentExecution_propagates() {
        let execution = CurrentExecution(playerId: "p2", cardNumber: 3, cardType: "jonin")
        let state = SyncGameState.action(
            subPhase: .jonin, step: .execution,
            round: 1, currentExecution: execution
        )
        sut.handleObserverEvent(.stateChanged(state))
        XCTAssertEqual(sut.currentExecution?.playerId, "p2")
        XCTAssertEqual(sut.currentExecution?.cardType, "jonin")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 2: 階段轉換連鎖效果
    // ─────────────────────────────────────────────────────────────────

    func test_phaseTransition_clearsSeletions() {
        // 先設定有選取狀態
        sut.selectedCardIndex = 2
        sut.selectedCardIndices = [0, 1]
        sut.selectedTargetIds = ["p2"]

        // 進入下一個階段（action → reveal）
        let prevState = SyncGameState.action(subPhase: .spy, round: 1)
        sut.handleObserverEvent(.stateChanged(prevState))

        let nextState = SyncGameState.reveal(round: 1)
        sut.handleObserverEvent(.stateChanged(nextState))

        XCTAssertNil(sut.selectedCardIndex, "階段轉換應清除 selectedCardIndex")
        XCTAssertTrue(sut.selectedCardIndices.isEmpty, "階段轉換應清除 selectedCardIndices")
        XCTAssertTrue(sut.selectedTargetIds.isEmpty, "階段轉換應清除 selectedTargetIds")
    }

    func test_phaseTransition_resetsShowVictoryCheckPopup() {
        sut.showVictoryCheckPopup = true

        let state = SyncGameState.factionReveal(round: 2)
        sut.handleObserverEvent(.stateChanged(state))

        XCTAssertFalse(sut.showVictoryCheckPopup, "階段轉換應重置勝利檢查彈窗")
    }

    func test_phaseTransition_action_subPhaseChange_clearsSelections() {
        // action 子階段切換（spy → jonin）也會觸發狀態清除
        sut.selectedCardIndices = [0]

        let state1 = SyncGameState.action(subPhase: .spy, round: 1)
        sut.handleObserverEvent(.stateChanged(state1))
        let state2 = SyncGameState.action(subPhase: .jonin, round: 1)
        sut.handleObserverEvent(.stateChanged(state2))

        // StateApplicator 在子階段切換時也觸發 clearSelections
        XCTAssertTrue(sut.selectedCardIndices.isEmpty,
                      "子階段切換時應清除選取")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 3: 計算屬性整合（多欄位協作）
    // ─────────────────────────────────────────────────────────────────

    func test_needsMyAction_playerInRequired_notCompleted_returnsTrue() {
        // 設定 p1 在 required 但未完成
        let progress = GameProgress(required: ["p1", "p2"], completed: [])
        sut.handleObserverEvent(.progressChanged(progress))
        // p1 是 playerId，active mode 預設
        XCTAssertTrue(sut.needsMyAction)
    }

    func test_needsMyAction_playerCompleted_returnsFalse() {
        let progress = GameProgress(required: ["p1", "p2"], completed: ["p1"])
        sut.handleObserverEvent(.progressChanged(progress))
        XCTAssertFalse(sut.needsMyAction)
    }

    func test_needsMyAction_playerNotInRequired_returnsFalse() {
        let progress = GameProgress(required: ["p2", "p3"], completed: [])
        sut.handleObserverEvent(.progressChanged(progress))
        XCTAssertFalse(sut.needsMyAction, "不在 required 中不需要行動")
    }

    func test_phaseTitle_drafting_round1_returnsExpectedText() {
        sut.handleObserverEvent(.stateChanged(SyncGameState.drafting(round: 1)))
        XCTAssertEqual(sut.phaseTitle, "輪抽階段")
    }

    func test_phaseTitle_drafting_round2_includesRoundNumber() {
        sut.handleObserverEvent(.stateChanged(SyncGameState.drafting(round: 2)))
        XCTAssertTrue(sut.phaseTitle.contains("2"), "第二輪輪抽標題應包含輪數")
    }

    func test_phaseTitle_action_noSubPhase_returnsDefaultText() {
        sut.handleObserverEvent(.stateChanged(SyncGameState.action(round: 1)))
        XCTAssertEqual(sut.phaseTitle, "行動階段")
    }

    func test_connectionBannerText_unknown_returnsEmpty() {
        sut.connectionState = .unknown
        XCTAssertTrue(sut.connectionBannerText.isEmpty, ".unknown 狀態橫幅文字應為空字串")
    }

    func test_connectionBannerText_disconnected_returnsNonEmpty() {
        sut.connectionState = .disconnected
        XCTAssertFalse(sut.connectionBannerText.isEmpty, "斷線狀態應有提示文字")
    }

    func test_shouldShowConnectionBanner_disconnected_returnsTrue() {
        sut.connectionState = .disconnected
        XCTAssertTrue(sut.shouldShowConnectionBanner)
    }

    func test_shouldShowConnectionBanner_connected_returnsFalse() {
        sut.connectionState = .connected
        XCTAssertFalse(sut.shouldShowConnectionBanner)
    }

    func test_waitingPlayerNames_returnsNamesOfWaitingPlayers() {
        let progress = GameProgress(required: ["p1", "p2"], completed: ["p1"])
        sut.handleObserverEvent(.progressChanged(progress))
        // p2 is waiting
        XCTAssertTrue(sut.waitingPlayerNames.contains("Player 2"))
        XCTAssertFalse(sut.waitingPlayerNames.contains("Player 1"))
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 4: Progress 邏輯 — 非 Host 不觸發 allCompleted
    // ─────────────────────────────────────────────────────────────────

    func test_progressCompleted_nonHost_doesNotCallSyncService() {
        // sut 是非 Host，progress.isAllCompleted → 只更新 progress，不呼叫 Firebase
        let allDone = GameProgress(required: ["p1"], completed: ["p1"])
        sut.handleObserverEvent(.progressChanged(allDone))

        // 非 Host 不會呼叫 updateState / updateProgress
        XCTAssertTrue(mock.updatedStates.isEmpty, "非 Host 完成 progress 不應觸發 Firebase 寫入")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 5: stop() 歸零
    // ─────────────────────────────────────────────────────────────────

    func test_stop_resetsConnectionState() {
        sut.connectionState = .connected
        sut.stop()
        XCTAssertEqual(sut.connectionState, .unknown)
    }

    func test_stop_resetsQueuedSubmissionCount() {
        sut.queuedSubmissionCount = 5
        sut.stop()
        XCTAssertEqual(sut.queuedSubmissionCount, 0)
    }

    func test_stop_resetsPlayerPresences() {
        sut.playerPresences = ["p1": PlayerPresence(isConnected: true, lastSeen: Date())]
        sut.stop()
        XCTAssertTrue(sut.playerPresences.isEmpty)
    }

    func test_stop_resetsActiveHostId() {
        sut.activeHostId = "p1"
        sut.stop()
        XCTAssertNil(sut.activeHostId)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 6: currentPlayer 計算屬性
    // ─────────────────────────────────────────────────────────────────

    func test_currentPlayer_returnsPlayerMatchingPlayerId() {
        XCTAssertEqual(sut.currentPlayer?.id, "p1")
        XCTAssertEqual(sut.currentPlayer?.displayName, "Player 1")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 7: isObserverOnly / participationMode
    // ─────────────────────────────────────────────────────────────────

    func test_isObserverOnlyForCurrentRound_activeMode_returnsFalse() {
        // default mode is active
        XCTAssertFalse(sut.isObserverOnlyForCurrentRound)
    }

    func test_participationStatusBannerText_activeMode_returnsNil() {
        XCTAssertNil(sut.participationStatusBannerText)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 8: effectAnnouncement propagation
    // ─────────────────────────────────────────────────────────────────

    func test_stateChanged_effectAnnouncement_propagates() {
        let announcement = EffectAnnouncement(
            cardType: "jonin",
            actorId: "p2",
            actorName: "Player 2",
            targetId: "p1",
            targetName: "Player 1",
            isKill: true
        )
        var state = SyncGameState.action(subPhase: .jonin, step: .execution, round: 1)
        state.effectAnnouncement = announcement
        sut.handleObserverEvent(.stateChanged(state))
        XCTAssertEqual(sut.effectAnnouncement?.actorId, "p2")
        XCTAssertTrue(sut.effectAnnouncement?.isKill == true)
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 9: Log service integration
    // ─────────────────────────────────────────────────────────────────

    func test_observerEvent_logAppended_storedInGameLogService() {
        let entry = GameLogEntry.tricksterExecuted(
            actorId: "p1",
            actorName: "Player 1",
            effect: .judge,
            publicMessage: "測試訊息"
        )
        sut.handleObserverEvent(.logAppended(entry))
        XCTAssertFalse(sut.gameLogService.logs.isEmpty, "日誌條目應存入 gameLogService")
    }

    // MARK: ─────────────────────────────────────────────────────────────
    // Group 10: submitTargetSelection guard logic（同步部分）
    // ─────────────────────────────────────────────────────────────────

    func test_toggleTarget_noRequirement_doesNotAddTarget() {
        // 無 currentExecution → currentTargetRequirement == .none
        sut.currentExecution = nil
        sut.toggleTarget("p2")
        XCTAssertTrue(sut.selectedTargetIds.isEmpty, "無目標需求時不應加入 selectedTargetIds")
    }

    func test_submitTargetSelection_noExecution_doesNotSubmit() async {
        sut.currentExecution = nil
        sut.selectedTargetIds = ["p2"]
        await sut.submitTargetSelection()
        // 無 currentExecution → guard 直接 return，mock 不應有寫入
        XCTAssertTrue(mock.updatedStates.isEmpty)
    }
}

@MainActor
private final class TestGameSessionFacade: GameSessionFacadeProtocol {
    private let gateway: any GameSessionGateway

    init(gateway: any GameSessionGateway) {
        self.gateway = gateway
    }

    func prepareRuntime(gameId: String, playerId: String, isHost: Bool) -> PreparedGameSessionRuntime {
        let tokenAwardHandler = HonorTokenAwardHandler()
        let actionExecutionManager = ActionExecutionManager()
        let mockPlayerCoordinator = MockPlayerCoordinator()

        return PreparedGameSessionRuntime(
            session: TestGameSession(gateway: gateway),
            runtimeDependencies: GameRuntimeDependencies(
                tokenAwardHandler: tokenAwardHandler,
                gameStateHandler: GameStateHandler(
                    playerId: playerId,
                    tokenAwardHandler: tokenAwardHandler
                ),
                cardActionHandler: CardActionHandler(),
                submissionHandler: SubmissionHandler(),
                actionExecutionManager: actionExecutionManager,
                phaseTransitionCoordinator: PhaseTransitionCoordinator(),
                interactionHandler: InteractionHandler(actionExecutionManager: actionExecutionManager),
                summaryLogger: GameSummaryLogger(),
                hostControlObserver: HostControlObserver(),
                submissionService: GameSubmissionService(),
                tokenRefreshService: HonorTokenRefreshService(),
                mockPlayerCoordinator: mockPlayerCoordinator,
                hostPhaseCoordinator: HostPhaseCoordinator(roomRepository: TestRoomRepository()),
                presenceCoordinator: PresenceCoordinator(mockPlayerCoordinator: mockPlayerCoordinator)
            ),
        )
    }
}

private final class TestGameSession: GameSessionProtocol {
    @MainActor let gateway: any GameSessionGateway
    @MainActor let roundScoringUseCase: any RoundScoringUseCaseProtocol

    @MainActor
    init(gateway: any GameSessionGateway) {
        self.gateway = gateway
        self.roundScoringUseCase = RoundScoringUseCase(syncService: gateway)
    }

    @MainActor
    func start(
        using context: any GameSessionLifecycleContext,
        services: GameSessionStartServices
    ) async throws {}

    @MainActor
    func stop() {}
}

@MainActor
private final class TestConnectionCoordinator: ConnectionCoordinating {
    func configure(
        onStateChange: ConnectionStateChangeHandler?,
        onReconnect: ConnectionReconnectHandler?
    ) {}

    func start() {}

    func stop() {}
}

@MainActor
private final class TestSessionRetainer {
    static let shared = TestSessionRetainer()

    private var retainedSessions: [AnyObject] = []

    func retain(_ session: any GameSessionProtocol) {
        retainedSessions.append(session)
    }
}

private final class TestRoomRepository: RoomRepository, @unchecked Sendable {
    func createRoom(host: Player, maxPlayers: Int) async throws -> Room { throw RoomError.roomNotFound }
    func joinRoom(roomCode: String, player: Player) async throws -> Room { throw RoomError.roomNotFound }
    func leaveRoom(roomId: String, playerId: String) async throws {}
    func closeRoom(roomId: String) async throws {}
    func getRoom(roomId: String) async throws -> Room { throw RoomError.roomNotFound }
    func findRoom(byCode roomCode: String) async throws -> Room? { nil }
    func updatePlayerReady(roomId: String, playerId: String, isReady: Bool) async throws {}
    func kickPlayer(roomId: String, playerId: String) async throws {}
    func updateRoomStatus(roomId: String, status: RoomStatus) async throws {}
    func observeRoom(roomId: String) -> AsyncStream<Room?> { AsyncStream { _ in } }
    func observePlayers(roomId: String) -> AsyncStream<[Player]> { AsyncStream { _ in } }
}
