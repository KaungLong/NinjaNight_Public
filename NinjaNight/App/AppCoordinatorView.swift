//
//  AppCoordinatorView.swift
//  NinjaNight
//

import SwiftUI

// MARK: - AppCoordinatorView

struct AppCoordinatorView: View {

    @ObservedObject var coordinator: AppCoordinator
    @State private var recoverableGameId: String?
    @State private var showRecoverableGameAlert = false
    @State private var hasCheckedRecoverableGame = false

    var body: some View {
        Group {
            switch coordinator.currentRoute {
            case .auth:
                coordinator.authCoordinator.makeView { user in
                    coordinator.currentUser = user
                    coordinator.navigateToLobby()
                    Task {
                        await RemoteConfigService.shared.refreshFromRemote()
                    }
                }

            case .lobby:
                coordinator.lobbyCoordinator.makeView(
                    user: coordinator.currentUser,
                    onRoomCreated: { room in
                        coordinator.navigateToRoom(roomId: room.id)
                    },
                    onRoomJoined: { room in
                        coordinator.navigateToRoom(roomId: room.id)
                    },
                    onSignOut: {
                        Task { await coordinator.signOut() }
                    },
                    onAccountDeleted: {
                        Task { await coordinator.signOut() }
                    }
                )

            case .room:
                if let roomCoordinator = coordinator.roomCoordinator {
                    roomCoordinator.makeView(
                        currentUserId: coordinator.currentUser?.id ?? "",
                        onGameStarted: { gameId in
                            coordinator.navigateToGame(gameId: gameId)
                        },
                        onWillLeave: {
                            coordinator.handleUserInitiatedLeave()
                        },
                        onLeave: {
                            coordinator.leaveRoom()
                        },
                        onRoomDeleted: {
                            coordinator.leaveRoom()
                        }
                    )
                }

            case .game:
                if let gameCoordinator = coordinator.gameCoordinator {
                    gameCoordinator.makeView(
                        currentUserId: coordinator.currentUser?.id ?? "",
                        onExit: {
                            coordinator.endGame()
                        }
                    )
                }
            }
        }
        .task(id: coordinator.currentRoute) {
            await evaluateRecoverableGamePromptIfNeeded()
        }
        .onChange(of: coordinator.isAuthenticated) { _, isAuthenticated in
            if !isAuthenticated {
                hasCheckedRecoverableGame = false
                recoverableGameId = nil
                showRecoverableGameAlert = false
            }
        }
        .alert("偵測到進行中的遊戲", isPresented: $showRecoverableGameAlert) {
            Button("回到對局") {
                guard let gameId = recoverableGameId else { return }
                coordinator.navigateToGame(gameId: gameId)
                recoverableGameId = nil
            }
            Button("不返回（清除紀錄）") {
                coordinator.dismissRecoverableGameReference()
                recoverableGameId = nil
            }
        } message: {
            Text("你有一場尚未結束的對局，是否立即回到該遊戲？")
        }
        .animation(.easeInOut(duration: 0.3), value: coordinator.currentRoute)
    }

    private func evaluateRecoverableGamePromptIfNeeded() async {
        guard coordinator.isAuthenticated else { return }
        guard case .lobby = coordinator.currentRoute else { return }
        guard !hasCheckedRecoverableGame else { return }

        hasCheckedRecoverableGame = true
        if let gameId = await coordinator.findRecoverableGameId() {
            await MainActor.run {
                recoverableGameId = gameId
                showRecoverableGameAlert = true
            }
        }
    }
}
