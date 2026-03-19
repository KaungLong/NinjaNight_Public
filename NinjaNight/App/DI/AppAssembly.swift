//
//  AppAssembly.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Swinject
import Foundation

// MARK: - App Assembly

/// App 層級的依賴組裝
/// 註冊 App 層級的服務和 Coordinators
struct AppAssembly: Assembly {
    
    func assemble(container: Container) {
        
        // MARK: - App Coordinator
        
        container.register(AppCoordinator.self) { resolver in
            AppCoordinator(
                container: resolver as! Container,
                authRepository: resolver.resolve(AuthRepository.self)!,
                roomRepository: resolver.resolve(RoomRepository.self)!,
                userDefaults: .standard
            )
        }.inObjectScope(.container)
    }
}
