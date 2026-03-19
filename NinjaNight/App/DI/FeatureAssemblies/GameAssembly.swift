//
//  GameAssembly.swift
//  NinjaNight
//
//  遊戲模組的依賴組裝（狀態同步架構）
//

import Swinject

// MARK: - Game Feature Assembly

/// 遊戲模組的依賴組裝
struct GameAssembly: Assembly {
    
    func assemble(container: Container) {
        // MARK: - ViewModels
        
        // 多人模式 GameViewModel
        container.register(GameViewModel.self) { 
            (resolver, gameId: String, playerId: String, isHost: Bool, players: [Player]) in
            let gameSessionFacade = resolver.resolve(GameSessionFacadeProtocol.self)!
            return GameViewModel(
                gameId: gameId,
                playerId: playerId,
                isHost: isHost,
                players: players,
                preparedRuntime: gameSessionFacade.prepareRuntime(
                    gameId: gameId,
                    playerId: playerId,
                    isHost: isHost
                ),
                services: GameViewModelServices(
                    gameLogService: GameLogService(),
                    counterCardService: CounterCardService(playerId: playerId),
                    connectionCoordinator: ConnectionCoordinator()
                )
            )
        }
        
        container.register(DraftViewModel.self) {
            (resolver, allPlayers: [Player], playerId: String) in
            DraftViewModel(
                draftEngine: DraftEngine(),
                allPlayers: allPlayers,
                playerId: playerId
            )
        }
        
        // MARK: - Coordinator
        
        container.register(GameCoordinator.self) { (resolver, gameId: String) in
            GameCoordinator(
                container: resolver as! Container,
                gameId: gameId,
                loadGameContextUseCase: resolver.resolve(LoadGameContextUseCase.self)!
            )
        }
    }
}
