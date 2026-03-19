//
//  DomainAssembly.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Swinject

// MARK: - Domain Assembly

/// Domain 層級的依賴組裝
/// 註冊 Domain services 與 GameEngine
struct DomainAssembly: Assembly {
    
    func assemble(container: Container) {
        
        // MARK: - Game Engine (Actor)
        
        container.register(GameEngine.self) { resolver in
            GameEngine(
                winConditionChecker: resolver.resolve(WinConditionChecker.self)!
            )
        }.inObjectScope(.container)
        
        container.register(WinConditionChecker.self) { _ in
            WinConditionChecker()
        }
        
        container.register(DraftEngine.self) { _ in
            DraftEngine()
        }
        
        container.register(ReactionResolver.self) { _ in
            ReactionResolver()
        }
    }
}
