//
//  LobbyView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - LobbyView

struct LobbyView: View {
    
    // MARK: - Constants
    
    private enum Constants {
        static let buttonHeight: CGFloat = 52
        static let buttonCornerRadius: CGFloat = 14
        static let imageCornerRadius: CGFloat = 28
    }
    
    // MARK: - Properties
    
    @ObservedObject private var viewModel: LobbyViewModel
    @Binding private var presentedSheet: LobbySheet?
    
    // MARK: - ViewModel Factories
    
    private let createRoomViewModelFactory: () -> CreateRoomViewModel
    private let joinRoomViewModelFactory: () -> JoinRoomViewModel
    private let settingsViewModelFactory: () -> SettingsViewModel
    private let onPresentCreateRoom: () -> Void
    private let onPresentJoinRoom: () -> Void
    private let onPresentSettings: () -> Void
    
    // MARK: - Callbacks
    
    var onRoomCreated: ((Room) -> Void)?
    var onRoomJoined: ((Room) -> Void)?
    var onSignOut: (() -> Void)?
    var onAccountDeleted: (() -> Void)?
    
    // MARK: - Initialization
    
    init(
        viewModel: LobbyViewModel,
        presentedSheet: Binding<LobbySheet?>,
        createRoomViewModelFactory: @escaping () -> CreateRoomViewModel,
        joinRoomViewModelFactory: @escaping () -> JoinRoomViewModel,
        settingsViewModelFactory: @escaping () -> SettingsViewModel,
        onPresentCreateRoom: @escaping () -> Void,
        onPresentJoinRoom: @escaping () -> Void,
        onPresentSettings: @escaping () -> Void,
        onRoomCreated: ((Room) -> Void)? = nil,
        onRoomJoined: ((Room) -> Void)? = nil,
        onSignOut: (() -> Void)? = nil,
        onAccountDeleted: (() -> Void)? = nil
    ) {
        self._viewModel = ObservedObject(wrappedValue: viewModel)
        self._presentedSheet = presentedSheet
        self.createRoomViewModelFactory = createRoomViewModelFactory
        self.joinRoomViewModelFactory = joinRoomViewModelFactory
        self.settingsViewModelFactory = settingsViewModelFactory
        self.onPresentCreateRoom = onPresentCreateRoom
        self.onPresentJoinRoom = onPresentJoinRoom
        self.onPresentSettings = onPresentSettings
        self.onRoomCreated = onRoomCreated
        self.onRoomJoined = onRoomJoined
        self.onSignOut = onSignOut
        self.onAccountDeleted = onAccountDeleted
    }
    
    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            ZStack {
                backgroundView
                
                VStack(spacing: 0) {
                    // 主視覺圖片
                    logoImage
                    
                    // 歡迎文字
                    welcomeText
                        .padding(.top, Spacing.md)
                    
                    Spacer()
                        .frame(minHeight: Spacing.lg, maxHeight: Spacing.xxl)
                    
                    // 按鈕
                    actionButtons
                    
                    Spacer()
                        .frame(minHeight: Spacing.md, maxHeight: Spacing.lg)
                    
                    // 底部資訊
                    bottomInfo
                }
                .padding(.horizontal, Spacing.screenPadding)
                .padding(.bottom, Spacing.lg)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    signOutButton
                }
            }
        }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .createRoom:
                CreateRoomSheet(
                    viewModel: createRoomViewModelFactory(),
                    onRoomCreated: { room in
                        presentedSheet = nil
                        onRoomCreated?(room)
                    }
                )
            case .joinRoom:
                JoinRoomSheet(
                    viewModel: joinRoomViewModelFactory(),
                    onRoomJoined: { room in
                        presentedSheet = nil
                        onRoomJoined?(room)
                    }
                )
            case .settings:
                SettingsView(
                    viewModel: settingsViewModelFactory(),
                    onSignOut: {
                        presentedSheet = nil
                        onSignOut?()
                    },
                    onAccountDeleted: {
                        presentedSheet = nil
                        onAccountDeleted?()
                    }
                )
            }
        }
    }
    
    // MARK: - Background
    
    private var backgroundView: some View {
        NNBackground()
    }
    
    // MARK: - Sign Out Button
    
    private var signOutButton: some View {
        Button {
            onSignOut?()
        } label: {
            Image(systemName: "rectangle.portrait.and.arrow.right")
                .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityLabel("登出")
    }
    
    // MARK: - Logo Image
    
    private var logoImage: some View {
        GeometryReader { geometry in
            let size = geometry.size.width
            Image("NinjaNightLogo")
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: Constants.imageCornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: Constants.imageCornerRadius)
                        .stroke(Theme.craneColor.opacity(0.2), lineWidth: 1)
                )
        }
        .aspectRatio(1, contentMode: .fit)
    }
    
    // MARK: - Welcome Text
    
    private var welcomeText: some View {
        VStack(spacing: Spacing.xs) {
            Text("NINJA NIGHT")
                .font(.system(size: 32, weight: .bold, design: .serif))
                .tracking(6)
                .foregroundStyle(Theme.textPrimary)
            
            if let user = viewModel.user {
                Text("歡迎回來，\(user.displayName)")
                    .font(Typography.bodySmall)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                Text("忍者之夜")
                    .font(Typography.bodySmall)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
    
    // MARK: - Action Buttons
    
    private var actionButtons: some View {
        VStack(spacing: Spacing.sm) {
            NNButton("建立房間", style: .primary, icon: "plus.circle.fill") {
                onPresentCreateRoom()
            }
            .accessibilityLabel("建立房間")
            
            NNButton("加入房間", style: .secondary, icon: "person.2.fill") {
                onPresentJoinRoom()
            }
            .accessibilityLabel("加入房間")
            
            NNButton("個人設定", style: .ghost, icon: "gearshape.fill") {
                onPresentSettings()
            }
            .accessibilityLabel("個人設定")
        }
    }
    
    // MARK: - Bottom Info
    
    private var bottomInfo: some View {
        VStack(spacing: Spacing.sm) {
            // 陣營標籤
            HStack(spacing: Spacing.xs) {
                FactionTag(faction: .lotus)
                FactionTag(faction: .crane)
                FactionTag(faction: .ronin)
            }
            
            // 戰績 (若有)
            if let user = viewModel.user, user.totalGames > 0 {
                HStack(spacing: Spacing.lg) {
                    StatItem(value: "\(user.totalGames)", label: "場次")
                    StatItem(value: "\(user.wins)", label: "勝場")
                    StatItem(value: user.winRateFormatted, label: "勝率")
                }
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    LobbyView(
        viewModel: LobbyViewModel(),
        presentedSheet: .constant(nil),
        createRoomViewModelFactory: {
            CreateRoomViewModel(
                createRoomUseCase: CreateRoomUseCase(roomRepository: PreviewLobbyRoomRepository()),
                loadCurrentUserUseCase: LoadCurrentUserUseCase(currentUserProvider: PreviewLobbyCurrentUserProvider())
            )
        },
        joinRoomViewModelFactory: {
            JoinRoomViewModel(
                joinRoomUseCase: JoinRoomUseCase(roomRepository: PreviewLobbyRoomRepository()),
                loadCurrentUserUseCase: LoadCurrentUserUseCase(currentUserProvider: PreviewLobbyCurrentUserProvider())
            )
        },
        settingsViewModelFactory: {
            SettingsViewModel(authRepository: PreviewLobbyAuthRepository())
        },
        onPresentCreateRoom: {},
        onPresentJoinRoom: {},
        onPresentSettings: {}
    )
}

private struct PreviewLobbyCurrentUserProvider: CurrentUserProvider {
    func getCurrentUser() async -> User? {
        .mock()
    }
}

private final class PreviewLobbyRoomRepository: RoomRepository, @unchecked Sendable {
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

private final class PreviewLobbyAuthRepository: AuthRepository, @unchecked Sendable {
    func signInWithApple(credential: AppleIDCredential) async throws -> User { .mock() }
    func signInWithGoogle(credential: GoogleIDCredential) async throws -> User { .mock() }
    func signOut() async throws {}
    func getCurrentUser() async -> User? { .mock() }
    func observeAuthState() -> AsyncStream<User?> { AsyncStream { _ in } }
    func updateUser(_ user: User) async throws {}
    func deleteAccount() async throws {}
}
#endif
