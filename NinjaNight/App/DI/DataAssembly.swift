//
//  DataAssembly.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Swinject

// MARK: - Data Assembly

/// Data 層級的依賴組裝
/// 註冊 Repositories 和 Data Sources
struct DataAssembly: Assembly {
    
    func assemble(container: Container) {
        
        // MARK: - Data Sources
        
        container.register(AppleSignInService.self) { _ in
            AppleSignInService()
        }

        container.register(GoogleSignInService.self) { _ in
            GoogleSignInService()
        }
        
        container.register(FirebaseAuthService.self) { _ in
            FirebaseAuthService()
        }
        
        container.register(FirestoreService.self) { _ in
            FirestoreService()
        }
        
        container.register(FirestoreUserService.self) { _ in
            FirestoreUserService()
        }
        
        container.register(RealtimeDatabaseService.self) { _ in
            RealtimeDatabaseService()
        }
        
        // MARK: - Repositories
        
        container.register(AuthRepository.self) { resolver in
            FirebaseAuthRepository(
                firebaseAuthService: resolver.resolve(FirebaseAuthService.self)!,
                firestoreUserService: resolver.resolve(FirestoreUserService.self)!
            )
        }.inObjectScope(.container)
        
        container.register(RoomRepository.self) { resolver in
            FirestoreRoomRepository(
                firestoreService: resolver.resolve(FirestoreService.self)!
            )
        }.inObjectScope(.container)
        
        container.register(GameRepository.self) { resolver in
            RealtimeGameRepository(
                realtimeService: resolver.resolve(RealtimeDatabaseService.self)!
            )
        }.inObjectScope(.container)
    }
}
