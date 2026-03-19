//
//  GameSessionFacade.swift
//  NinjaNight
//

import Foundation

// MARK: - PreparedGameSessionRuntime

@MainActor
struct PreparedGameSessionRuntime {
    let session: any GameSessionProtocol
    let runtimeDependencies: GameRuntimeDependencies
}

// MARK: - Game Session Lifecycle Ports

@MainActor
protocol GameSessionLifecycleContext: AnyObject {
    var playerId: String { get }
    var isHost: Bool { get set }
    var activeHostId: String? { get set }
    var players: [Player] { get set }
    var progress: GameProgress { get }
    var connectionState: GameConnectionState { get set }
    var disconnectedTakeoverAlert: DisconnectedTakeoverAlert? { get set }

    func handleObserverEvent(_ event: GameObserverEvent)
    func handleAllPlayersCompleted() async
}

@MainActor
struct GameSessionStartServices {
    let counterCardService: any CounterCardSyncConfiguring
    let connectionCoordinator: any ConnectionCoordinating
}

// MARK: - GameSessionProtocol

@MainActor
protocol GameSessionProtocol: AnyObject {
    var gateway: any GameSessionGateway { get }
    var roundScoringUseCase: any RoundScoringUseCaseProtocol { get }

    func start(
        using context: any GameSessionLifecycleContext,
        services: GameSessionStartServices
    ) async throws
    func stop()
}

// MARK: - GameSessionFacadeProtocol

protocol GameSessionFacadeProtocol: AnyObject {
    func prepareRuntime(gameId: String, playerId: String, isHost: Bool) -> PreparedGameSessionRuntime
}

// MARK: - DefaultGameSession

@MainActor
final class DefaultGameSession: GameSessionProtocol {
    let gateway: any GameSessionGateway
    let roundScoringUseCase: any RoundScoringUseCaseProtocol

    private let observerUseCase: GameObserverUseCase
    private let runtimeDependencies: GameRuntimeDependencies
    private weak var connectionCoordinator: (any ConnectionCoordinating)?
    private var observerHandler: (@MainActor (GameObserverEvent) -> Void)?

    init(
        gateway: any GameSessionGateway,
        runtimeDependencies: GameRuntimeDependencies
    ) {
        self.gateway = gateway
        self.roundScoringUseCase = RoundScoringUseCase(syncService: gateway)
        self.observerUseCase = GameObserverUseCase(syncService: gateway)
        self.runtimeDependencies = runtimeDependencies
    }

    func start(
        using context: any GameSessionLifecycleContext,
        services: GameSessionStartServices
    ) async throws {
        try await gateway.start()
        connectionCoordinator = services.connectionCoordinator

        services.connectionCoordinator.configure(
            onStateChange: { [weak context] newState in
                context?.connectionState = newState
            },
            onReconnect: { [weak self] in
                guard let self else { return }
                do {
                    try await self.gateway.resyncSnapshot()
                    try await self.gateway.flushQueuedSubmissions()
                } catch {
                    Logger.error("❌ [Resync] Snapshot pull failed: \(error)")
                }
            }
        )
        services.connectionCoordinator.start()

        if let initialHostId = context.activeHostId {
            try await gateway.ensureHostControlInitialized(initialHostId: initialHostId)
        }

        runtimeDependencies.hostControlObserver.configure(
            localPlayerId: context.playerId,
            initialIsHost: context.isHost,
            onHostChanged: { [weak context] newHostId in
                guard let context else { return }
                context.activeHostId = newHostId
                var updatedPlayers = context.players
                for idx in updatedPlayers.indices {
                    updatedPlayers[idx].isHost = (updatedPlayers[idx].id == newHostId)
                }
                context.players = updatedPlayers
            },
            onBecameHost: { [weak self, weak context] in
                guard let self, let context else { return }
                context.isHost = true
                context.disconnectedTakeoverAlert = nil
                self.gateway.updateHostMode(true)
                self.runtimeDependencies.submissionHandler.startObservingSubmissions()
                do {
                    try await self.gateway.resyncSnapshot()
                } catch {
                    Logger.error("❌ [HostControl] Host takeover resync failed: \(error)")
                }
                if context.progress.isAllCompleted {
                    await context.handleAllPlayersCompleted()
                } else {
                    await self.runtimeDependencies.mockPlayerCoordinator.triggerAutoSubmit()
                }
            },
            onLostHost: { [weak self, weak context] in
                guard let self, let context else { return }
                context.isHost = false
                context.disconnectedTakeoverAlert = nil
                self.gateway.updateHostMode(false)
                self.runtimeDependencies.submissionHandler.stopObservingSubmissions()
            }
        )
        runtimeDependencies.hostControlObserver.start(syncService: gateway)

        services.counterCardService.configure(syncService: gateway)
        runtimeDependencies.gameStateHandler.subscribeCounterCardService(services.counterCardService)

        observerHandler = { [weak context] event in
            context?.handleObserverEvent(event)
        }
        if let observerHandler {
            observerUseCase.start(handler: observerHandler)
        }

        runtimeDependencies.presenceCoordinator.startObservingPublicPlayers(syncService: gateway)
        runtimeDependencies.presenceCoordinator.startObservingPresence(syncService: gateway)

        if context.isHost {
            try await runtimeDependencies.submissionHandler.initializeGame()
        }
    }

    func stop() {
        observerHandler = nil
        observerUseCase.stop()
        connectionCoordinator?.stop()
        connectionCoordinator = nil
        runtimeDependencies.presenceCoordinator.reset()
        runtimeDependencies.hostControlObserver.stop()
        gateway.stop()
    }
}

// MARK: - DefaultGameSessionFacade

final class DefaultGameSessionFacade: GameSessionFacadeProtocol {

    private let gatewayFactory: (String, String, Bool) -> any GameSessionGateway
    private let runtimeDependenciesFactory: @MainActor (String) -> GameRuntimeDependencies

    init(
        gatewayFactory: @escaping (String, String, Bool) -> any GameSessionGateway,
        runtimeDependenciesFactory: @escaping @MainActor (String) -> GameRuntimeDependencies
    ) {
        self.gatewayFactory = gatewayFactory
        self.runtimeDependenciesFactory = runtimeDependenciesFactory
    }

    func prepareRuntime(gameId: String, playerId: String, isHost: Bool) -> PreparedGameSessionRuntime {
        let runtimeDependencies = runtimeDependenciesFactory(playerId)
        let gateway = gatewayFactory(gameId, playerId, isHost)
        return PreparedGameSessionRuntime(
            session: DefaultGameSession(
                gateway: gateway,
                runtimeDependencies: runtimeDependencies
            ),
            runtimeDependencies: runtimeDependencies
        )
    }
}
