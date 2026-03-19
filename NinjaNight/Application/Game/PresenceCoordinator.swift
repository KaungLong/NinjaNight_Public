//
//  PresenceCoordinator.swift
//  NinjaNight
//
//  集中管理 Presence 觀察、Public Players 同步、斷線接管評估
//  擁有 PresenceEventHandler + DisconnectedTakeoverCoordinator
//

import Foundation

// MARK: - PresenceCoordinatorContext

/// PresenceCoordinator 所需的 VM 讀寫介面
@MainActor
protocol PresenceCoordinatorContext: AnyObject {
    var isHost: Bool { get }
    var playerId: String { get }
    var gameId: String { get }
    var players: [Player] { get set }
    var allPlayers: [Player] { get set }
    var activeHostId: String? { get set }
    var roundParticipationStates: [String: RoundParticipationState] { get set }
    var phase: GamePhase { get }
    var subPhase: ActionSubPhase? { get }
    var step: ActionStep? { get }
    var round: Int { get }
    var syncService: (any GameSessionGateway)? { get }
    var publicPlayers: [String: PublicPlayerData] { get set }
    var revealedFactionPlayerIds: Set<String> { get set }
    var myTokens: [HonorToken] { get set }
    var playerPresences: [String: PlayerPresence] { get set }
    var disconnectedTakeoverAlert: DisconnectedTakeoverAlert? { get set }
    func isAutomatedPlayer(_ id: String) -> Bool
    func applyHostControl(_ state: HostControlState)
}

// MARK: - PresenceCoordinator

/// Presence 觀察 + Public Players 同步 + 斷線接管評估
@MainActor
final class PresenceCoordinator {

    // MARK: - Owned Services

    private let presenceEventHandler = PresenceEventHandler()
    private let takeoverCoordinator: DisconnectedTakeoverCoordinator

    // MARK: - Observer Tasks

    private var publicPlayersTask: Task<Void, Never>?
    private var presenceTask: Task<Void, Never>?

    // MARK: - Context

    private weak var context: PresenceCoordinatorContext?

    // MARK: - Init

    init(mockPlayerCoordinator: MockPlayerCoordinator) {
        self.takeoverCoordinator = DisconnectedTakeoverCoordinator(mockPlayerCoordinator: mockPlayerCoordinator)
    }

    func setContext(_ context: PresenceCoordinatorContext) {
        self.context = context
    }

    func reset() {
        publicPlayersTask?.cancel()
        publicPlayersTask = nil
        presenceTask?.cancel()
        presenceTask = nil
        presenceEventHandler.reset()
        takeoverCoordinator.reset()
    }

    // MARK: - Public Players Observation

    func startObservingPublicPlayers(syncService: any GameSessionGateway) {
        guard let context else { return }
        let localPlayerId = context.playerId

        publicPlayersTask?.cancel()
        publicPlayersTask = Task {
            for await publicPlayers in syncService.publicPlayersStream {
                await MainActor.run {
                    guard let context = self.context else { return }
                    context.publicPlayers = publicPlayers
                    context.revealedFactionPlayerIds = Set(
                        publicPlayers.values
                            .filter { $0.isFactionRevealed }
                            .map { $0.playerId }
                    )
                    let result = PlayerPublicDataSync.sync(
                        players: context.players,
                        from: publicPlayers,
                        localPlayerId: localPlayerId
                    )
                    context.players = result.players
                    context.myTokens = result.myTokens
                    Logger.game("👥 Public players updated: \(publicPlayers.count) players, \(context.revealedFactionPlayerIds.count) revealed")
                }
            }
        }
    }

    // MARK: - Presence Observation

    func startObservingPresence(syncService: any GameSessionGateway) {
        presenceTask?.cancel()
        presenceTask = Task {
            for await presences in syncService.presenceStream {
                await MainActor.run {
                    guard let context = self.context else { return }
                    context.playerPresences = presences
                    let ctx = self.makePresenceContext()

                    // 1. 連線日誌
                    let logEntries = self.presenceEventHandler.evaluateConnectivityLogs(presences: presences, context: ctx)
                    if !logEntries.isEmpty {
                        Task {
                            do {
                                try await syncService.appendLogs(logEntries)
                            } catch {
                                Logger.error("❌ Failed to append connectivity logs: \(error)")
                            }
                        }
                    }

                    // 2. Host Failover 評估
                    if let eval = self.presenceEventHandler.evaluateHostFailover(presences: presences, context: ctx) {
                        self.presenceEventHandler.markFailoverAttempt()
                        Logger.gameImportant("👑 [HostFailover] Attempting takeover: \(eval.oldHostId) -> \(eval.newHostId)")
                        Task { [weak self] in
                            guard let self else { return }
                            await self.attemptHostFailover(from: eval.oldHostId, to: eval.newHostId, syncService: syncService)
                        }
                    }

                    // 3. 接管評估
                    self.applyTakeoverEvaluation(
                        self.presenceEventHandler.evaluateTakeoverCandidates(presences: presences, context: ctx),
                        presences: presences
                    )
                }
            }
        }
    }

    // MARK: - Takeover Actions (called from VM public methods)

    func postponeDisconnectedTakeoverPrompt() {
        guard let context else { return }
        if takeoverCoordinator.postponePrompt(currentAlert: context.disconnectedTakeoverAlert) != nil {
            context.disconnectedTakeoverAlert = nil
        }
    }

    func confirmDisconnectedPlayerTakeover(
        targetId: String,
        onTriggerAutoSubmit: @escaping (String) -> Void
    ) {
        guard let context, context.isHost else { return }
        let result = takeoverCoordinator.confirmTakeover(targetId: targetId)
        context.disconnectedTakeoverAlert = nil
        context.roundParticipationStates[result.targetId] = result.newParticipationState

        if let syncService = context.syncService {
            let playerName = context.players.first(where: { $0.id == targetId })?.displayName ?? targetId
            persistParticipationStateChange(
                playerId: targetId,
                logMessage: "\(playerName) 已切換為暫時 Mock 接管，本回合由系統代操作",
                syncService: syncService
            )
        }
        onTriggerAutoSubmit(targetId)
    }

    func syncMockAutomation(with states: [String: RoundParticipationState]) {
        takeoverCoordinator.syncMockAutomation(with: states)
    }

    // MARK: - Private Helpers

    private func makePresenceContext() -> PresenceContext {
        guard let context else {
            fatalError("PresenceCoordinator context not set")
        }
        return PresenceContext(
            isHost: context.isHost,
            localPlayerId: context.playerId,
            players: context.players,
            activeHostId: context.activeHostId,
            roundParticipationStates: context.roundParticipationStates,
            temporarilyMockControlledPlayerIds: takeoverCoordinator.temporarilyMockControlledPlayerIds,
            dismissedTakeoverPromptPlayerIds: takeoverCoordinator.dismissedTakeoverPromptPlayerIds,
            automatedPlayerIds: Set(context.players.map(\.id).filter { context.isAutomatedPlayer($0) }),
            disconnectedTakeoverAlertPlayerId: context.disconnectedTakeoverAlert?.playerId
        )
    }

    private func applyTakeoverEvaluation(_ eval: TakeoverEvaluation, presences: [String: PlayerPresence]) {
        guard let context else { return }
        let application = takeoverCoordinator.applyEvaluation(eval, currentParticipationStates: context.roundParticipationStates)

        for (pid, newState) in application.isolatedToSpectating {
            context.roundParticipationStates[pid] = newState
            if let syncService = context.syncService {
                let playerName = context.players.first(where: { $0.id == pid })?.displayName ?? pid
                persistParticipationStateChange(
                    playerId: pid,
                    logMessage: "\(playerName) 已恢復連線，暫時改為觀戰，將於下回合恢復參與",
                    syncService: syncService
                )
            }
            Logger.gameImportant("👀 [Takeover] Player \(pid) reconnected during isolation, switched to spectating")
        }

        switch application.alertUpdate {
        case .clear:
            context.disconnectedTakeoverAlert = nil
        case .show(let alert):
            context.disconnectedTakeoverAlert = alert
            Logger.gameImportant("⚠️ [Takeover] Candidate offline player detected: \(alert.displayName)")
        case .noChange:
            break
        }
    }

    private func persistParticipationStateChange(
        playerId: String,
        logMessage: String,
        syncService: any GameSessionGateway
    ) {
        Task { [weak self] in
            guard let self, let context = self.context else { return }
            var state = syncService.currentState ?? SyncGameState(
                phase: context.phase,
                subPhase: context.subPhase,
                step: context.step,
                round: context.round
            )
            state.roundParticipation = context.roundParticipationStates
            do {
                try await syncService.updateState(state)
                let entry = GameLogEntry(
                    type: .playerConnectionChanged,
                    actorId: "system",
                    actorName: "系統",
                    publicMessage: logMessage,
                    isHighlight: true,
                    round: context.round
                )
                try? await syncService.appendLog(entry)
            } catch {
                Logger.error("❌ [Takeover] Failed to persist roundParticipation for \(playerId): \(error)")
            }
        }
    }

    private func attemptHostFailover(
        from oldHostId: String,
        to newHostId: String,
        syncService: any GameSessionGateway
    ) async {
        guard let context else { return }
        do {
            guard let newState = try await syncService.attemptHostFailover(
                expectedHostId: oldHostId,
                candidateHostId: newHostId
            ) else {
                Logger.game("👑 [HostFailover] Takeover aborted (stale host control)")
                return
            }

            await MainActor.run {
                context.applyHostControl(newState)
            }

            do {
                let firestoreService = FirestoreService()
                try await firestoreService.transferRoomHost(
                    roomId: context.gameId,
                    from: oldHostId,
                    to: newHostId
                )
            } catch {
                Logger.warning("⚠️ [HostFailover] Firestore host transfer failed: \(error.localizedDescription)")
            }

            if newState.activeHostId == context.playerId {
                let oldHostName = context.players.first(where: { $0.id == oldHostId })?.displayName ?? "原房主"
                let newHostName = context.players.first(where: { $0.id == context.playerId })?.displayName ?? "新房主"
                let entries: [GameLogEntry] = [
                    .playerConnectionChanged(
                        playerId: oldHostId,
                        playerName: oldHostName,
                        isConnected: false
                    ),
                    GameLogEntry(
                        type: .playerConnectionChanged,
                        actorId: "system",
                        actorName: "系統",
                        publicMessage: "偵測到房主離線，已啟動接班流程",
                        isHighlight: true
                    ),
                    GameLogEntry(
                        type: .playerConnectionChanged,
                        actorId: "system",
                        actorName: "系統",
                        publicMessage: "房主已切換為 \(newHostName)",
                        isHighlight: true
                    )
                ]
                try? await syncService.appendLogs(entries)
            }
        } catch {
            Logger.error("❌ [HostFailover] Takeover failed: \(error)")
        }
    }
}
