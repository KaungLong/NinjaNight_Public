//
//  RoomCoordinator.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Swinject
import Combine

// MARK: - RoomCoordinator

/// 房間流程 Coordinator
@MainActor
final class RoomCoordinator: ObservableObject, Coordinator {
    
    // MARK: - Properties
    
    var childCoordinators: [Coordinator] = []
    private let container: Container
    let roomId: String
    
    // MARK: - Published
    
    @Published var navigationPath = NavigationPath()
    
    // MARK: - Callbacks
    
    var onGameStarted: ((String) -> Void)?
    var onLeaveRoom: (() -> Void)?
    
    // MARK: - Initialization
    
    init(container: Container, roomId: String) {
        self.container = container
        self.roomId = roomId
        Logger.ui("RoomCoordinator initialized for room: \(roomId)")
    }
    
    // MARK: - Coordinator
    
    func start() {
        Logger.ui("RoomCoordinator started")
    }
    
    // MARK: - Actions
    
    func startGame(gameId: String) {
        onGameStarted?(gameId)
    }
    
    func leaveRoom() {
        onLeaveRoom?()
    }
    
    // MARK: - Factory Methods
    
    func makeWaitingRoomViewModel() -> WaitingRoomViewModel {
        container.resolve(WaitingRoomViewModel.self)!
    }

    func makeHeartbeatService() -> HeartbeatService {
        container.resolve(HeartbeatService.self)!
    }

    func makeMockPlayerService() -> MockPlayerService {
        container.resolve(MockPlayerService.self)!
    }

    func makeView(
        currentUserId: String,
        onGameStarted: @escaping (String) -> Void,
        onWillLeave: @escaping () -> Void,
        onLeave: @escaping () -> Void,
        onRoomDeleted: @escaping () -> Void
    ) -> some View {
        NavigationStack {
            RoomCoordinatorView(
                viewModel: makeWaitingRoomViewModel(),
                heartbeatService: makeHeartbeatService(),
                mockPlayerService: makeMockPlayerService(),
                roomId: roomId,
                currentUserId: currentUserId,
                onGameStart: onGameStarted,
                onWillLeave: onWillLeave,
                onLeave: onLeave,
                onRoomDeleted: onRoomDeleted
            )
        }
    }
}

// MARK: - RoomCoordinatorView

private struct RoomCoordinatorView: View {
    @StateObject private var viewModel: WaitingRoomViewModel
    @StateObject private var heartbeatService: HeartbeatService
    @StateObject private var mockPlayerService: MockPlayerService

    let roomId: String
    let currentUserId: String
    let onGameStart: ((String) -> Void)?
    let onWillLeave: (() -> Void)?
    let onLeave: (() -> Void)?
    let onRoomDeleted: (() -> Void)?

    init(
        viewModel: WaitingRoomViewModel,
        heartbeatService: HeartbeatService,
        mockPlayerService: MockPlayerService,
        roomId: String,
        currentUserId: String,
        onGameStart: ((String) -> Void)? = nil,
        onWillLeave: (() -> Void)? = nil,
        onLeave: (() -> Void)? = nil,
        onRoomDeleted: (() -> Void)? = nil
    ) {
        self._viewModel = StateObject(wrappedValue: viewModel)
        self._heartbeatService = StateObject(wrappedValue: heartbeatService)
        self._mockPlayerService = StateObject(wrappedValue: mockPlayerService)
        self.roomId = roomId
        self.currentUserId = currentUserId
        self.onGameStart = onGameStart
        self.onWillLeave = onWillLeave
        self.onLeave = onLeave
        self.onRoomDeleted = onRoomDeleted
    }

    var body: some View {
        Group {
            if viewModel.isLoading {
                loadingView
            } else if let displayRoom = viewModel.room {
                WaitingRoomView(
                    viewModel: viewModel,
                    room: displayRoom,
                    mockPlayerService: mockPlayerService,
                    currentUserId: currentUserId,
                    onWillLeave: onWillLeave,
                    onLeave: onLeave
                )
            } else {
                errorView
            }
        }
        .task(id: currentUserId) {
            viewModel.setup(roomId: roomId, currentUserId: currentUserId)
            await viewModel.startObserving()
            heartbeatService.start(roomId: roomId, playerId: currentUserId)
        }
        .onChange(of: viewModel.startedGameId) { _, gameId in
            if let gameId {
                onGameStart?(gameId)
            }
        }
        .onDisappear {
            viewModel.stopObserving()
            heartbeatService.stop()
        }
        .alert("已被踢出房間", isPresented: $viewModel.showKickedAlert) {
            Button("確定") {
                onLeave?()
            }
            .accessibilityLabel("確定離開房間")
        } message: {
            Text("房主已將你移出房間")
        }
        .alert("房間已解散", isPresented: $viewModel.showRoomDeletedAlert) {
            Button("確定") {
                onRoomDeleted?() ?? onLeave?()
            }
            .accessibilityLabel("確定返回大廳")
        } message: {
            Text("房主已離開，房間已關閉")
        }
    }

    private var loadingView: some View {
        ZStack {
            Color(hex: "#1a1a2e").ignoresSafeArea()

            VStack(spacing: Spacing.md) {
                ProgressView()
                    .scaleEffect(1.5)
                    .tint(.white)
                Text("載入房間...")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(.white)
            }
        }
    }

    private var errorView: some View {
        ZStack {
            Color(hex: "#1a1a2e").ignoresSafeArea()

            VStack(spacing: Spacing.md) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 50))
                    .foregroundStyle(.orange)

                Text(viewModel.error ?? "無法載入房間")
                    .font(Typography.bodyLarge)
                    .foregroundStyle(.white)

                Button("返回大廳") {
                    onLeave?()
                }
                .padding()
                .background(Theme.lotusColor)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusMedium))
            }
        }
    }
}
