//
//  AuthCoordinator.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Swinject
import Combine

// MARK: - AuthCoordinator

/// 認證流程 Coordinator
@MainActor
final class AuthCoordinator: ObservableObject, Coordinator {
    
    // MARK: - Properties
    
    var childCoordinators: [Coordinator] = []
    private let container: Container
    
    // MARK: - Published
    
    @Published var navigationPath = NavigationPath()
    
    // MARK: - Callbacks
    
    var onSignInSuccess: ((User) -> Void)?
    
    // MARK: - Initialization
    
    init(container: Container) {
        self.container = container
        Logger.ui("AuthCoordinator initialized")
    }
    
    // MARK: - Coordinator
    
    func start() {
        Logger.ui("AuthCoordinator started")
    }
    
    // MARK: - Factory Methods
    
    func makeAuthViewModel() -> AuthViewModel {
        container.resolve(AuthViewModel.self)!
    }

    func makeView(onSignInSuccess: @escaping (User) -> Void) -> some View {
        WelcomeView(viewModel: makeAuthViewModel(), onSignInSuccess: onSignInSuccess)
    }
}
