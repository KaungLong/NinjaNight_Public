//
//  AuthAssembly.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Swinject

// MARK: - Auth Feature Assembly

/// 認證模組的依賴組裝
struct AuthAssembly: Assembly {
    
    func assemble(container: Container) {
        
        // MARK: - ViewModels
        
        container.register(AuthViewModel.self) { resolver in
            AuthViewModel(
                appleSignInUseCase: resolver.resolve(SignInWithAppleUseCase.self)!,
                googleSignInUseCase: resolver.resolve(SignInWithGoogleUseCase.self)!,
                googleSignInProvider: resolver.resolve(GoogleSignInService.self)!
            )
        }
        
        // MARK: - Coordinator
        
        container.register(AuthCoordinator.self) { resolver in
            AuthCoordinator(
                container: resolver as! Container
            )
        }
    }
}
