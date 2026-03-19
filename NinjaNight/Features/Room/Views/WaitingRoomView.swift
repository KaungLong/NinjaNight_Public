//
//  WaitingRoomView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import UIKit

// MARK: - WaitingRoomView

/// 等待室畫面
struct WaitingRoomView: View {
    
    // MARK: - Properties
    
    @ObservedObject var viewModel: WaitingRoomViewModel
    let room: Room
    let currentUserId: String
    let mockPlayerService: MockPlayerService?
    
    // MARK: - State
    
    @State private var showTestControls = false
    @State private var showRoomCodeCopiedFeedback = false
    
    // MARK: - Callbacks
    
    var onWillLeave: (() -> Void)?  // 離開前呼叫（設置標誌）
    var onLeave: (() -> Void)?       // 離開後呼叫（導航）
    
    // MARK: - Initialization
    
    init(
        viewModel: WaitingRoomViewModel,
        room: Room,
        mockPlayerService: MockPlayerService? = nil,
        currentUserId: String = "",
        onWillLeave: (() -> Void)? = nil,
        onLeave: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.room = room
        self.mockPlayerService = mockPlayerService
        self.currentUserId = currentUserId
        self.onWillLeave = onWillLeave
        self.onLeave = onLeave
    }
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            backgroundGradient
            
            VStack(spacing: Spacing.md) {
                // Room Summary Section (房間代碼 + 陣營資訊)
                roomCodeSection
                
                // Player List
                playerListSection
                    .frame(maxHeight: .infinity, alignment: .top)
                
                // Action Buttons
                actionSection
            }
            .padding(Spacing.screenPadding)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    Task {
                        onWillLeave?()  // 先設置離開標誌
                        await viewModel.leaveRoom()
                        onLeave?()
                    }
                } label: {
                    Image(systemName: "xmark")
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("離開房間")
            }
            
            // 測試控制按鈕 (僅房主可見)
            if isHost && AppConfigStore.shared.waitingRoomTestControlsEnabled {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showTestControls = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .sheet(isPresented: $showTestControls) {
            if let mockPlayerService {
                TestControlSheet(
                    mockPlayerService: mockPlayerService,
                    roomId: room.id,
                    existingPlayers: room.players,
                    maxPlayers: room.maxPlayers
                )
            }
        }
        .alert("錯誤", isPresented: .constant(viewModel.error != nil)) {
            Button("確定") {
                viewModel.error = nil
            }
            .accessibilityLabel("關閉錯誤提示")
        } message: {
            Text(viewModel.error ?? "")
        }
    }
    
    // MARK: - Subviews
    
    private var backgroundGradient: some View {
        NNBackground()
    }
    
    private var roomCodeSection: some View {
        VStack(spacing: Spacing.sm) {
            Text("房間代碼")
                .font(Typography.titleSmall)
                .foregroundStyle(Theme.textTertiary)
            
            Button {
                copyRoomCode()
            } label: {
                HStack(spacing: Spacing.xs) {
                    Text(room.roomCode)
                        .font(.system(size: 34, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.textPrimary)
                        .tracking(6)
                    
                    Image(systemName: showRoomCodeCopiedFeedback ? "checkmark.circle.fill" : "doc.on.doc")
                        .font(Typography.labelLarge)
                        .foregroundStyle(showRoomCodeCopiedFeedback ? Theme.success : Theme.textTertiary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("複製房間代碼 \(room.roomCode)")
            
            if showRoomCodeCopiedFeedback {
                Text("已複製房間代碼")
                    .font(Typography.labelMedium)
                    .foregroundStyle(Theme.success)
                    .transition(.opacity)
            }

            Divider()
                .overlay(Theme.textTertiary.opacity(0.2))

            // 角色分配資訊
            HStack(spacing: Spacing.lg) {
                RoleInfoBadge(
                    icon: GameEmoji.Faction.lotus,
                    label: "蓮",
                    count: lotusCount,
                    color: Theme.lotusColor
                )
                
                RoleInfoBadge(
                    icon: GameEmoji.Faction.crane,
                    label: "鶴",
                    count: craneCount,
                    color: Theme.craneColor
                )
                
                if room.hasRonin {
                    RoleInfoBadge(
                        icon: GameEmoji.Faction.ronin,
                        label: "浪人",
                        count: 1,
                        color: Theme.roninColor
                    )
                }
            }
            
            // 遊戲說明
            Text(gameDescription)
                .font(Typography.bodyMedium)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(Spacing.md)
        .nnCardStyle()
    }
    
    private var playerListSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text("玩家列表")
                    .font(Typography.titleMedium)
                    .foregroundStyle(Theme.textSecondary)
                
                Spacer()
                
                // 準備狀態統計
                Text("\(readyCount)/\(room.playerCount) 準備")
                    .font(Typography.labelLarge)
                    .foregroundStyle(room.allPlayersReady ? Theme.success : Theme.warning)
            }
            
            ScrollView {
                LazyVStack(spacing: Spacing.sm) {
                    ForEach(room.players) { player in
                        PlayerRowView(
                            player: player,
                            isCurrentUser: player.id == currentUserId,
                            canKick: isHost && !player.isHost,
                            onKick: {
                                kickPlayer(player)
                            }
                        )
                    }
                    
                    // Empty Slots
                    ForEach(0..<max(0, room.maxPlayers - room.playerCount), id: \.self) { _ in
                        EmptySlotView()
                    }
                }
            }
        }
    }
    
    // MARK: - Kick Player
    
    private func kickPlayer(_ player: Player) {
        Task {
            await viewModel.kickPlayer(player.id)
        }
    }

    private func copyRoomCode() {
        UIPasteboard.general.string = room.roomCode
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        withAnimation(.easeInOut(duration: 0.15)) {
            showRoomCodeCopiedFeedback = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            withAnimation(.easeInOut(duration: 0.2)) {
                showRoomCodeCopiedFeedback = false
            }
        }
    }
    
    private var actionSection: some View {
        VStack(spacing: Spacing.md) {
            // Ready Button (for non-host)
            if !isHost {
                NNButton(
                    viewModel.isReady ? "取消準備" : "準備",
                    style: viewModel.isReady ? .ghost : .secondary,
                    icon: viewModel.isReady ? "checkmark.circle.fill" : "circle",
                    isLoading: viewModel.isLoading
                ) {
                    viewModel.toggleReady()
                }
                .accessibilityLabel(viewModel.isReady ? "取消準備" : "準備")
            }
            
            // Start Game Button (for host)
            if isHost {
                NNButton(
                    "開始遊戲",
                    style: .primary,
                    icon: "play.fill",
                    isLoading: viewModel.isStartingGame,
                    isDisabled: !room.canStartGame
                ) {
                    startGame()
                }
                .accessibilityLabel("開始遊戲")
                
                if !room.canStartGame {
                    Text(startGameHint)
                        .font(Typography.bodyMedium)
                        .foregroundStyle(Theme.warning)
                }
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var isHost: Bool {
        room.hostId == currentUserId
    }
    
    private var readyCount: Int {
        room.players.filter { $0.isReady || $0.isHost }.count
    }
    
    /// 蓮陣營人數
    private var lotusCount: Int {
        let total = room.playerCount
        if room.hasRonin {
            return (total - 1) / 2
        }
        return total / 2
    }
    
    /// 鶴陣營人數
    private var craneCount: Int {
        let total = room.playerCount
        if room.hasRonin {
            return (total - 1) / 2
        }
        return total / 2
    }
    
    private var gameDescription: String {
        if room.playerCount < 4 {
            return "需要 4-11 人才能開始遊戲（目前 \(room.playerCount)/\(room.maxPlayers) 人）"
        }
        
        var desc = "蓮 vs 鶴 對決"
        if room.hasRonin {
            desc += "，浪人獨自求勝"
        }
        return desc
    }
    
    private var startGameHint: String {
        if room.playerCount < 4 {
            return "需要至少 4 人才能開始"
        }
        if !room.allPlayersReady {
            return "等待所有玩家準備"
        }
        return ""
    }
    
    // MARK: - Actions
    
    private func startGame() {
        Task {
            _ = await viewModel.startGame()
        }
    }
}

// MARK: - RoleInfoBadge

struct RoleInfoBadge: View {
    let icon: String
    let label: String
    let count: Int
    let color: Color
    
    var body: some View {
        VStack(spacing: Spacing.xxs) {
            Text(icon)
                .font(.system(size: 28))
            
            Text("\(label) x\(count)")
                .font(Typography.bodyMedium)
                .foregroundStyle(color)
        }
        .frame(minWidth: 60)
        .padding(.vertical, Spacing.sm)
        .padding(.horizontal, Spacing.md)
        .background(color.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusSmall))
    }
}

// MARK: - PlayerRowView

struct PlayerRowView: View {
    let player: Player
    var isCurrentUser: Bool = false
    var canKick: Bool = false
    var onKick: (() -> Void)?
    
    var body: some View {
        HStack {
            // Avatar with connection status
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(player.isHost ? Theme.lotusColor : Theme.craneColor)
                    .frame(width: 40, height: 40)
                    .overlay {
                        Text(String(player.displayName.prefix(1)))
                            .font(Typography.titleMedium)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .overlay {
                        if isCurrentUser {
                            Circle()
                                .strokeBorder(Theme.accent, lineWidth: 2)
                        }
                    }
                
                // Connection status indicator
                Circle()
                    .fill(connectionStatusColor)
                    .frame(width: 12, height: 12)
                    .overlay {
                        Circle()
                            .strokeBorder(.black.opacity(0.3), lineWidth: 1)
                    }
                    .offset(x: 2, y: 2)
            }
            
            // Name
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.xs) {
                    Text(player.displayName)
                        .font(Typography.titleMedium)
                        .foregroundStyle(Theme.textPrimary)
                    
                    if isCurrentUser {
                        Text("(你)")
                            .font(Typography.labelMedium)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                
                if player.isHost {
                    Text("房主")
                        .font(Typography.labelMedium)
                        .foregroundStyle(Theme.warning)
                }
            }
            
            Spacer()
            
            // Ready Status
            if player.isHost {
                Image(systemName: "crown.fill")
                    .foregroundStyle(Theme.warning)
                    .font(.title2)
            } else {
                Image(systemName: player.isReady ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(player.isReady ? Theme.success : Theme.textTertiary)
                    .font(.title)
            }
            
            // Kick Button (房主可見)
            if canKick {
                Button {
                    onKick?()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.error.opacity(0.8))
                        .font(.title2)
                }
                .accessibilityLabel("踢除 \(player.displayName)")
            }
        }
        .padding(Spacing.md)
        .background(isCurrentUser ? Theme.backgroundTertiary : Theme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusMedium))
    }
    
    // MARK: - Computed Properties
    
    private var connectionStatusColor: Color {
        switch player.connectionStatus {
        case .online:
            return Theme.success
        case .idle:
            return Theme.warning
        case .offline:
            return Theme.error
        }
    }
}

// MARK: - EmptySlotView

struct EmptySlotView: View {
    var body: some View {
        HStack {
            Circle()
                .strokeBorder(Theme.textTertiary.opacity(0.3), lineWidth: 2)
                .frame(width: 40, height: 40)
            
            Text("等待玩家加入...")
                .font(Typography.bodyLarge)
                .foregroundStyle(Theme.textTertiary)
            
            Spacer()
        }
        .padding(Spacing.md)
        .background(Theme.backgroundSecondary.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusMedium))
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    NavigationStack {
        WaitingRoomView(
            viewModel: WaitingRoomViewModel(
                observeRoomUseCase: ObserveRoomUseCase(roomRepository: PreviewWaitingRoomRepository()),
                toggleReadyUseCase: ToggleReadyUseCase(roomRepository: PreviewWaitingRoomRepository()),
                startGameUseCase: StartGameUseCase(
                    roomRepository: PreviewWaitingRoomRepository(),
                    gameRepository: PreviewGameRepository()
                ),
                leaveRoomUseCase: LeaveRoomUseCase(roomRepository: PreviewWaitingRoomRepository()),
                kickPlayerUseCase: KickPlayerUseCase(roomRepository: PreviewWaitingRoomRepository())
            ),
            room: .mock(playerCount: 5),
            currentUserId: "player_0"
        )
    }
}

private final class PreviewWaitingRoomRepository: RoomRepository, @unchecked Sendable {
    func createRoom(host: Player, maxPlayers: Int) async throws -> Room { .mock(hostId: host.id) }
    func joinRoom(roomCode: String, player: Player) async throws -> Room { .mock() }
    func leaveRoom(roomId: String, playerId: String) async throws {}
    func closeRoom(roomId: String) async throws {}
    func getRoom(roomId: String) async throws -> Room { .mock(id: roomId) }
    func findRoom(byCode roomCode: String) async throws -> Room? { .mock() }
    func updatePlayerReady(roomId: String, playerId: String, isReady: Bool) async throws {}
    func kickPlayer(roomId: String, playerId: String) async throws {}
    func updateRoomStatus(roomId: String, status: RoomStatus) async throws {}
    func observeRoom(roomId: String) -> AsyncStream<Room?> { AsyncStream { _ in } }
    func observePlayers(roomId: String) -> AsyncStream<[Player]> { AsyncStream { _ in } }
}

private final class PreviewGameRepository: GameRepository, @unchecked Sendable {
    func startGame(room: Room) async throws -> StartedGame {
        let state = GameState(phase: .dealing, round: 1, countdown: 3, players: room.players)
        return StartedGame(gameId: room.id, initialState: state)
    }

    func endGame(gameId: String) async throws {}
    func getGameState(gameId: String) async throws -> GameState { .mock() }
    func updatePhase(gameId: String, phase: GamePhase) async throws {}
    func updateSubPhase(gameId: String, subPhase: ActionSubPhase) async throws {}
    func updateCountdown(gameId: String, countdown: Int) async throws {}
    func updatePlayer(gameId: String, player: Player) async throws {}
    func setFactionCard(gameId: String, playerId: String, factionCard: FactionCard) async throws {}
    func setPlayerHand(gameId: String, playerId: String, hand: [NinjaCard]) async throws {}
    func killPlayer(gameId: String, playerId: String) async throws {}
    func submitAction(gameId: String, action: PlayerAction) async throws {}
    func getActions(gameId: String, round: Int) async throws -> [PlayerAction] { [] }
    func observeGameState(gameId: String) -> AsyncStream<GameState> { AsyncStream { _ in } }
    func observePlayers(gameId: String) -> AsyncStream<[Player]> { AsyncStream { _ in } }
    func observeActions(gameId: String, subPhase: ActionSubPhase) -> AsyncStream<PlayerAction> { AsyncStream { _ in } }
}
#endif
