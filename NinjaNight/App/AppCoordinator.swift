//
//  AppCoordinator.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Combine
import Swinject

// MARK: - AppRoute

/// App 根層級路由
enum AppRoute: Hashable {
    case auth
    case lobby
    case room(roomId: String)
    case game(gameId: String)
}

// MARK: - AppCoordinator

/// App 根 Coordinator
/// 管理整個 App 的導航流程和狀態
@MainActor
final class AppCoordinator: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var currentRoute: AppRoute = .auth
    @Published var isAuthenticated: Bool = false
    @Published var currentUser: User?
    
    // MARK: - Child Coordinators
    
    var childCoordinators: [Coordinator] = []
    let authCoordinator: AuthCoordinator
    let lobbyCoordinator: LobbyCoordinator
    @Published private(set) var roomCoordinator: RoomCoordinator?
    @Published private(set) var gameCoordinator: GameCoordinator?
    
    // MARK: - Dependencies
    
    private let container: Container
    private let authRepository: AuthRepository
    private let roomRepository: RoomRepository
    private let userDefaults: UserDefaults
    private let recoverableHeartbeatExpiration: TimeInterval = 30 * 60
    
    // MARK: - Initialization
    
    init(
        container: Container,
        authRepository: AuthRepository,
        roomRepository: RoomRepository,
        userDefaults: UserDefaults
    ) {
        self.container = container
        self.authRepository = authRepository
        self.roomRepository = roomRepository
        self.userDefaults = userDefaults
        self.authCoordinator = container.resolve(AuthCoordinator.self)!
        self.lobbyCoordinator = container.resolve(LobbyCoordinator.self)!
        self.childCoordinators = [authCoordinator, lobbyCoordinator]
        setupAuthObserver()
    }
    
    // MARK: - Setup
    
    private func setupAuthObserver() {
        Task {
            // 檢查當前登入狀態
            if let user = await authRepository.getCurrentUser() {
                self.currentUser = user
                self.isAuthenticated = true
                self.currentRoute = .lobby
                await RemoteConfigService.shared.refreshFromRemote()
            }
            
            // 監聽認證狀態變化
            for await user in authRepository.observeAuthState() {
                self.currentUser = user
                self.isAuthenticated = user != nil
                
                if user == nil {
                    self.currentRoute = .auth
                } else {
                    await RemoteConfigService.shared.refreshFromRemote()
                }
            }
        }
    }
    
    // MARK: - Navigation
    
    /// 導航到大廳
    func navigateToLobby() {
        currentRoute = .lobby
        Logger.ui("Navigating to Lobby")
    }
    
    /// 導航到房間
    func navigateToRoom(roomId: String) {
        roomCoordinator = container.resolve(RoomCoordinator.self, argument: roomId)
        currentRoute = .room(roomId: roomId)
        rememberLastRoomId(roomId)
        Logger.ui("Navigating to Room: \(roomId)")
    }
    
    /// 導航到遊戲
    func navigateToGame(gameId: String) {
        if case .game(let currentGameId) = currentRoute, currentGameId == gameId {
            Logger.ui("Ignoring duplicate navigation to Game: \(gameId)")
            return
        }

        gameCoordinator = container.resolve(GameCoordinator.self, argument: gameId)
        currentRoute = .game(gameId: gameId)
        rememberLastRoomId(gameId)
        Logger.ui("Navigating to Game: \(gameId)")
    }
    
    /// 登出並返回認證畫面
    func signOut() async {
        do {
            try await authRepository.signOut()
            currentRoute = .auth
            currentUser = nil
            isAuthenticated = false
            roomCoordinator = nil
            gameCoordinator = nil
            clearLastRoomId()
            Logger.auth("User signed out")
        } catch {
            Logger.error(error, message: "Sign out failed", category: .auth)
        }
    }
    
    /// 離開房間返回大廳
    func leaveRoom() {
        roomCoordinator = nil
        currentRoute = .lobby
        clearLastRoomId()
        Logger.ui("Left room, returning to Lobby")
    }
    
    /// 遊戲結束返回大廳
    func endGame() {
        gameCoordinator = nil
        currentRoute = .lobby
        clearLastRoomId()
        Logger.ui("Game ended, returning to Lobby")
    }

    /// 檢查是否存在可恢復的進行中遊戲
    func findRecoverableGameId() async -> String? {
        guard let userId = currentUser?.id else { return nil }
        guard let lastRoomId = userDefaults.string(forKey: Constants.UserDefaultsKeys.lastRoomId),
              !lastRoomId.isEmpty else {
            return nil
        }

        do {
            let room = try await roomRepository.getRoom(roomId: lastRoomId)
            guard room.status == .playing else {
                clearLastRoomId()
                return nil
            }
            guard let currentPlayer = room.players.first(where: { $0.id == userId || $0.userId == userId }) else {
                clearLastRoomId()
                return nil
            }
            let heartbeatAge = max(0, Date().timeIntervalSince(currentPlayer.lastSeen))
            guard heartbeatAge <= recoverableHeartbeatExpiration else {
                clearLastRoomId()
                Logger.ui("Recoverable game reference expired due to stale heartbeat: \(Int(heartbeatAge))s")
                return nil
            }
            return room.id
        } catch {
            clearLastRoomId()
            return nil
        }
    }

    /// 使用者拒絕本次恢復提示時呼叫
    func dismissRecoverableGameReference() {
        clearLastRoomId()
    }

    /// 使用者主動按下離開房間/離開遊戲時呼叫
    /// 立即清除可恢復對局參考，避免後續誤觸發重連提示
    func handleUserInitiatedLeave() {
        clearLastRoomId()
        Logger.ui("Cleared recoverable game reference due to user-initiated leave")
    }

    private func rememberLastRoomId(_ roomId: String) {
        userDefaults.set(roomId, forKey: Constants.UserDefaultsKeys.lastRoomId)
    }

    private func clearLastRoomId() {
        userDefaults.removeObject(forKey: Constants.UserDefaultsKeys.lastRoomId)
    }
}

// MARK: - Coordinator Protocol Conformance

extension AppCoordinator: Coordinator {
    func start() {
        Logger.info("AppCoordinator started")
    }
}

#if DEBUG
extension AppCoordinator {
    static var preview: AppCoordinator {
        let container = Container()
        container.register(AuthCoordinator.self) { resolver in
            AuthCoordinator(container: resolver as! Container)
        }
        container.register(LobbyCoordinator.self) { resolver in
            LobbyCoordinator(container: resolver as! Container)
        }

        let userDefaults = UserDefaults(suiteName: "AppCoordinatorPreview")!
        userDefaults.removePersistentDomain(forName: "AppCoordinatorPreview")

        let coordinator = AppCoordinator(
            container: container,
            authRepository: PreviewAuthRepository(),
            roomRepository: PreviewRoomRepository(),
            userDefaults: userDefaults
        )
        coordinator.isAuthenticated = true
        coordinator.currentUser = .mock()
        coordinator.currentRoute = .lobby
        return coordinator
    }
}

private final class PreviewAuthRepository: AuthRepository, @unchecked Sendable {
    func signInWithApple(credential: AppleIDCredential) async throws -> User { .mock() }
    func signInWithGoogle(credential: GoogleIDCredential) async throws -> User { .mock() }
    func signOut() async throws {}
    func getCurrentUser() async -> User? { .mock() }
    func observeAuthState() -> AsyncStream<User?> { AsyncStream { _ in } }
    func updateUser(_ user: User) async throws {}
    func deleteAccount() async throws {}
}

private final class PreviewRoomRepository: RoomRepository, @unchecked Sendable {
    func createRoom(host: Player, maxPlayers: Int) async throws -> Room { .mock() }
    func joinRoom(roomCode: String, player: Player) async throws -> Room { .mock() }
    func leaveRoom(roomId: String, playerId: String) async throws {}
    func closeRoom(roomId: String) async throws {}
    func getRoom(roomId: String) async throws -> Room { .mock() }
    func findRoom(byCode roomCode: String) async throws -> Room? { nil }
    func updatePlayerReady(roomId: String, playerId: String, isReady: Bool) async throws {}
    func kickPlayer(roomId: String, playerId: String) async throws {}
    func updateRoomStatus(roomId: String, status: RoomStatus) async throws {}
    func observeRoom(roomId: String) -> AsyncStream<Room?> { AsyncStream { _ in } }
    func observePlayers(roomId: String) -> AsyncStream<[Player]> { AsyncStream { _ in } }
}
#endif
