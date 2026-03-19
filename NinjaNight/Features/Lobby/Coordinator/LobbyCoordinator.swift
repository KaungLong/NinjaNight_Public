//
//  LobbyCoordinator.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Swinject
import Combine

// MARK: - LobbyRoute

enum LobbyRoute: Hashable {
    case createRoom
    case joinRoom
}

// MARK: - LobbySheet

enum LobbySheet: String, Identifiable {
    case createRoom
    case joinRoom
    case settings

    var id: String { rawValue }
}

// MARK: - LobbyCoordinator

/// 大廳流程 Coordinator
@MainActor
final class LobbyCoordinator: ObservableObject, Coordinator {
    
    // MARK: - Properties
    
    var childCoordinators: [Coordinator] = []
    private let container: Container
    
    // MARK: - Published
    
    @Published var navigationPath = NavigationPath()
    @Published var presentedSheet: LobbySheet?
    
    // MARK: - Callbacks
    
    var onRoomCreated: ((Room) -> Void)?
    var onRoomJoined: ((Room) -> Void)?
    
    // MARK: - Initialization
    
    init(container: Container) {
        self.container = container
        Logger.ui("LobbyCoordinator initialized")
    }
    
    // MARK: - Coordinator
    
    func start() {
        Logger.ui("LobbyCoordinator started")
    }
    
    // MARK: - Navigation
    
    func navigateToCreateRoom() {
        presentedSheet = .createRoom
    }
    
    func navigateToJoinRoom() {
        presentedSheet = .joinRoom
    }

    func navigateToSettings() {
        presentedSheet = .settings
    }
    
    func pop() {
        guard !navigationPath.isEmpty else { return }
        navigationPath.removeLast()
    }

    func dismissSheet() {
        presentedSheet = nil
    }
    
    // MARK: - Factory Methods
    
    func makeLobbyViewModel() -> LobbyViewModel {
        LobbyViewModel()
    }
    
    func makeCreateRoomViewModel() -> CreateRoomViewModel {
        container.resolve(CreateRoomViewModel.self)!
    }
    
    func makeJoinRoomViewModel() -> JoinRoomViewModel {
        container.resolve(JoinRoomViewModel.self)!
    }
    
    func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            authRepository: container.resolve(AuthRepository.self)!
        )
    }

    func makeView(
        user: User?,
        onRoomCreated: @escaping (Room) -> Void,
        onRoomJoined: @escaping (Room) -> Void,
        onSignOut: @escaping () -> Void,
        onAccountDeleted: @escaping () -> Void
    ) -> some View {
        LobbyCoordinatorView(
            coordinator: self,
            user: user,
            onRoomCreated: onRoomCreated,
            onRoomJoined: onRoomJoined,
            onSignOut: onSignOut,
            onAccountDeleted: onAccountDeleted
        )
    }
}

// MARK: - LobbyCoordinatorView

private struct LobbyCoordinatorView: View {
    @ObservedObject var coordinator: LobbyCoordinator
    @StateObject private var viewModel: LobbyViewModel
    let user: User?
    let onRoomCreated: (Room) -> Void
    let onRoomJoined: (Room) -> Void
    let onSignOut: () -> Void
    let onAccountDeleted: () -> Void

    init(
        coordinator: LobbyCoordinator,
        user: User?,
        onRoomCreated: @escaping (Room) -> Void,
        onRoomJoined: @escaping (Room) -> Void,
        onSignOut: @escaping () -> Void,
        onAccountDeleted: @escaping () -> Void
    ) {
        self.coordinator = coordinator
        self.user = user
        self.onRoomCreated = onRoomCreated
        self.onRoomJoined = onRoomJoined
        self.onSignOut = onSignOut
        self.onAccountDeleted = onAccountDeleted

        let viewModel = coordinator.makeLobbyViewModel()
        viewModel.user = user
        self._viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        LobbyView(
            viewModel: viewModel,
            presentedSheet: Binding(
                get: { coordinator.presentedSheet },
                set: { coordinator.presentedSheet = $0 }
            ),
            createRoomViewModelFactory: { coordinator.makeCreateRoomViewModel() },
            joinRoomViewModelFactory: { coordinator.makeJoinRoomViewModel() },
            settingsViewModelFactory: { coordinator.makeSettingsViewModel() },
            onPresentCreateRoom: { coordinator.navigateToCreateRoom() },
            onPresentJoinRoom: { coordinator.navigateToJoinRoom() },
            onPresentSettings: { coordinator.navigateToSettings() },
            onRoomCreated: onRoomCreated,
            onRoomJoined: onRoomJoined,
            onSignOut: onSignOut,
            onAccountDeleted: onAccountDeleted
        )
        .onChange(of: user?.id) { _, _ in
            viewModel.user = user
        }
    }
}
