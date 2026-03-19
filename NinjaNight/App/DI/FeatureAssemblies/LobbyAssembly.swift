//
//  LobbyAssembly.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Swinject

// MARK: - Lobby Feature Assembly

/// 大廳模組的依賴組裝
struct LobbyAssembly: Assembly {
    
    func assemble(container: Container) {
        
        // MARK: - ViewModels
        
        container.register(LobbyViewModel.self) { _ in
            LobbyViewModel()
        }
        
        container.register(CreateRoomViewModel.self) { resolver in
            CreateRoomViewModel(
                createRoomUseCase: resolver.resolve(CreateRoomUseCase.self)!,
                loadCurrentUserUseCase: resolver.resolve(LoadCurrentUserUseCase.self)!
            )
        }
        
        container.register(JoinRoomViewModel.self) { resolver in
            JoinRoomViewModel(
                joinRoomUseCase: resolver.resolve(JoinRoomUseCase.self)!,
                loadCurrentUserUseCase: resolver.resolve(LoadCurrentUserUseCase.self)!
            )
        }
        
        // MARK: - Coordinator
        
        container.register(LobbyCoordinator.self) { resolver in
            LobbyCoordinator(
                container: resolver as! Container
            )
        }
    }
}
