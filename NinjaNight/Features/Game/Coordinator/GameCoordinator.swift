//
//  GameCoordinator.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Swinject
import Combine

// MARK: - GameSceneState

enum GameSceneState {
    case idle
    case loading
    case ready(gameViewModel: GameViewModel, draftViewModel: DraftViewModel)
    case failed(String)
}

// MARK: - GameCoordinator

/// 遊戲流程 Coordinator
@MainActor
final class GameCoordinator: ObservableObject, Coordinator {
    
    // MARK: - Properties
    
    var childCoordinators: [Coordinator] = []
    private let container: Container
    private let loadGameContextUseCase: LoadGameContextUseCase
    let gameId: String
    private var loadedUserId: String?
    
    // MARK: - Published
    
    @Published var navigationPath = NavigationPath()
    @Published private(set) var sceneState: GameSceneState = .idle
    
    // MARK: - Callbacks
    
    var onGameEnded: (() -> Void)?
    
    // MARK: - Initialization
    
    init(container: Container, gameId: String, loadGameContextUseCase: LoadGameContextUseCase) {
        self.container = container
        self.gameId = gameId
        self.loadGameContextUseCase = loadGameContextUseCase
        Logger.ui("GameCoordinator initialized for game: \(gameId)")
    }
    
    // MARK: - Coordinator
    
    func start() {
        Logger.ui("GameCoordinator started")
    }
    
    // MARK: - Actions
    
    func endGame() {
        onGameEnded?()
    }
    
    // MARK: - Factory Methods
    
    func makeGameViewModel() -> GameViewModel {
        fatalError("Use makeView(currentUserId:onExit:) to build the game flow")
    }
    
    func makeDraftViewModel(allPlayers: [Player], playerId: String) -> DraftViewModel {
        container.resolve(DraftViewModel.self, arguments: allPlayers, playerId)!
    }

    func loadIfNeeded(currentUserId: String) async {
        if loadedUserId == currentUserId {
            switch sceneState {
            case .loading, .ready:
                return
            case .idle, .failed:
                break
            }
        }

        sceneState = .loading

        do {
            let context = try await loadGameContextUseCase.execute(
                gameId: gameId,
                currentUserId: currentUserId
            )

            let gameViewModel = container.resolve(
                GameViewModel.self,
                arguments: gameId,
                currentUserId,
                context.isHost,
                context.players
            )!
            let draftViewModel = makeDraftViewModel(allPlayers: context.players, playerId: currentUserId)

            // Keep draft interactions wired at the flow assembly boundary.
            draftViewModel.onPassCards = { [weak gameViewModel] _, selectedIndex, keptCard in
                Task {
                    await gameViewModel?.submitDraftSelection(keptIndex: selectedIndex, keptCard: keptCard)
                }
            }

            draftViewModel.onRound2Selection = { [weak gameViewModel] keptCard, discardedCard, selectedIndex in
                _ = discardedCard
                Task {
                    await gameViewModel?.submitDraftSelection(keptIndex: selectedIndex, keptCard: keptCard)
                }
            }

            draftViewModel.gameLogService = gameViewModel.gameLogService

            loadedUserId = currentUserId
            sceneState = .ready(gameViewModel: gameViewModel, draftViewModel: draftViewModel)
            Logger.gameImportant("✅ GameCoordinator loaded scene: isHost=\(context.isHost), players=\(context.players.count)")
        } catch {
            loadedUserId = currentUserId
            sceneState = .failed(error.localizedDescription)
            Logger.error("❌ Failed to load game scene: \(error)")
        }
    }

    func makeView(currentUserId: String, onExit: (() -> Void)?) -> some View {
        GameCoordinatorView(
            coordinator: self,
            currentUserId: currentUserId,
            onExit: onExit
        )
    }
}

// MARK: - GameCoordinatorView

private struct GameCoordinatorView: View {
    @ObservedObject var coordinator: GameCoordinator

    let currentUserId: String
    let onExit: (() -> Void)?

    var body: some View {
        Group {
            switch coordinator.sceneState {
            case .idle, .loading:
                loadingView

            case .ready(let gameViewModel, let draftViewModel):
                GameView(
                    viewModel: gameViewModel,
                    draftViewModel: draftViewModel,
                    gameId: coordinator.gameId,
                    currentUserId: currentUserId,
                    onExit: onExit
                )

            case .failed(let message):
                errorView(message: message)
            }
        }
        .task(id: currentUserId) {
            await coordinator.loadIfNeeded(currentUserId: currentUserId)
        }
    }

    private var loadingView: some View {
        ZStack {
            NNBackground()
            VStack(spacing: Spacing.md) {
                ProgressView()
                    .scaleEffect(1.5)
                    .tint(Theme.accent)
                Text("載入遊戲...")
                    .font(Typography.bodyLarge)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private func errorView(message: String) -> some View {
        ZStack {
            NNBackground()
            VStack(spacing: Spacing.md) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 50))
                    .foregroundStyle(Theme.warning)
                Text(message)
                    .font(Typography.bodyLarge)
                    .foregroundStyle(Theme.textPrimary)

                NNButton("返回", style: .secondary) {
                    onExit?()
                }
                .padding(.horizontal, Spacing.xxl)
            }
        }
    }
}
