//
//  ApplicationAssembly.swift
//  NinjaNight
//

import Swinject

// MARK: - Application Assembly

struct ApplicationAssembly: Assembly {

    func assemble(container: Container) {
        container.register(LoadCurrentUserUseCase.self) { resolver in
            LoadCurrentUserUseCase(
                currentUserProvider: resolver.resolve(AuthRepository.self)!
            )
        }

        container.register(SignInWithAppleUseCase.self) { resolver in
            SignInWithAppleUseCase(
                authRepository: resolver.resolve(AuthRepository.self)!
            )
        }

        container.register(SignInWithGoogleUseCase.self) { resolver in
            SignInWithGoogleUseCase(
                authRepository: resolver.resolve(AuthRepository.self)!
            )
        }

        container.register(CreateRoomUseCase.self) { resolver in
            CreateRoomUseCase(
                roomRepository: resolver.resolve(RoomRepository.self)!
            )
        }

        container.register(JoinRoomUseCase.self) { resolver in
            JoinRoomUseCase(
                roomRepository: resolver.resolve(RoomRepository.self)!
            )
        }

        container.register(ObserveRoomUseCase.self) { resolver in
            ObserveRoomUseCase(
                roomRepository: resolver.resolve(RoomRepository.self)!
            )
        }

        container.register(ToggleReadyUseCase.self) { resolver in
            ToggleReadyUseCase(
                roomRepository: resolver.resolve(RoomRepository.self)!
            )
        }

        container.register(StartGameUseCase.self) { resolver in
            StartGameUseCase(
                roomRepository: resolver.resolve(RoomRepository.self)!,
                gameRepository: resolver.resolve(GameRepository.self)!
            )
        }

        container.register(LeaveRoomUseCase.self) { resolver in
            LeaveRoomUseCase(
                roomRepository: resolver.resolve(RoomRepository.self)!
            )
        }

        container.register(KickPlayerUseCase.self) { resolver in
            KickPlayerUseCase(
                roomRepository: resolver.resolve(RoomRepository.self)!
            )
        }

        container.register(LoadGameContextUseCase.self) { resolver in
            LoadGameContextUseCase(
                roomRepository: resolver.resolve(RoomRepository.self)!
            )
        }

        container.register(GameSessionFacadeProtocol.self) { resolver in
            DefaultGameSessionFacade(
                gatewayFactory: { gameId, playerId, isHost in
                    FirebaseGameSessionGateway(gameId: gameId, playerId: playerId, isHost: isHost)
                },
                runtimeDependenciesFactory: { playerId in
                    let tokenAwardHandler = HonorTokenAwardHandler()
                    let actionExecutionManager = ActionExecutionManager()
                    let mockPlayerCoordinator = MockPlayerCoordinator()
                    return GameRuntimeDependencies(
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
                        hostPhaseCoordinator: HostPhaseCoordinator(
                            roomRepository: resolver.resolve(RoomRepository.self)!
                        ),
                        presenceCoordinator: PresenceCoordinator(mockPlayerCoordinator: mockPlayerCoordinator)
                    )
                }
            )
        }.inObjectScope(.container)
    }
}
