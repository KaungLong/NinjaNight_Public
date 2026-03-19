//
//  RoomAssembly.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Swinject

// MARK: - Room Feature Assembly

/// 房間模組的依賴組裝
struct RoomAssembly: Assembly {
    
    func assemble(container: Container) {

        container.register(HeartbeatService.self) { resolver in
            HeartbeatService(
                firestoreService: resolver.resolve(FirestoreService.self)!
            )
        }

        container.register(MockPlayerService.self) { resolver in
            MockPlayerService(
                firestoreService: resolver.resolve(FirestoreService.self)!
            )
        }
        
        // MARK: - ViewModels
        
        container.register(WaitingRoomViewModel.self) { resolver in
            WaitingRoomViewModel(
                observeRoomUseCase: resolver.resolve(ObserveRoomUseCase.self)!,
                toggleReadyUseCase: resolver.resolve(ToggleReadyUseCase.self)!,
                startGameUseCase: resolver.resolve(StartGameUseCase.self)!,
                leaveRoomUseCase: resolver.resolve(LeaveRoomUseCase.self)!,
                kickPlayerUseCase: resolver.resolve(KickPlayerUseCase.self)!
            )
        }
        
        // MARK: - Coordinator
        
        container.register(RoomCoordinator.self) { (resolver, roomId: String) in
            RoomCoordinator(
                container: resolver as! Container,
                roomId: roomId
            )
        }
    }
}
