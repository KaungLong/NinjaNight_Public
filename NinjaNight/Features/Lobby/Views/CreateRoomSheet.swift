//
//  CreateRoomSheet.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - CreateRoomSheet

struct CreateRoomSheet: View {
    
    // MARK: - Constants
    
    private enum Constants {
        static let buttonHeight: CGFloat = 52
        static let cornerRadius: CGFloat = 14
    }
    
    // MARK: - Properties
    
    @ObservedObject var viewModel: CreateRoomViewModel
    @Environment(\.dismiss) private var dismiss
    
    var onRoomCreated: ((Room) -> Void)?
    
    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.backgroundPrimary
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    headerSection
                        .padding(.top, Spacing.xl)
                    
                    Spacer()
                        .frame(height: Spacing.xxl)
                    
                    playerCountSelector
                    
                    if let error = viewModel.error {
                        errorView(error.localizedDescription)
                    }
                    
                    Spacer()
                    
                    createButton
                        .padding(.bottom, Spacing.lg)
                }
                .padding(.horizontal, Spacing.screenPadding)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    cancelButton
                }
            }
            .onChange(of: viewModel.createdRoom) { _, room in
                if let room = room {
                    onRoomCreated?(room)
                }
            }
        }
    }
    
    // MARK: - Cancel Button
    
    private var cancelButton: some View {
        Button("取消") {
            viewModel.reset()
            dismiss()
        }
        .foregroundStyle(Theme.textSecondary)
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: "plus.rectangle.on.folder.fill")
                .font(.system(size: 40))
                .foregroundStyle(Theme.lotusColor)
            
            Text("建立新房間")
                .font(Typography.headlineSmall)
                .foregroundStyle(Theme.textPrimary)
            
            Text("選擇遊戲人數後開始遊戲")
                .font(Typography.bodyLarge)
                .foregroundStyle(Theme.textTertiary)
        }
    }
    
    // MARK: - Player Count Selector
    
    private var playerCountSelector: some View {
        VStack(spacing: Spacing.lg) {
            // 人數顯示
            VStack(spacing: Spacing.xs) {
                Text("\(viewModel.maxPlayers)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                
                Text("位玩家")
                    .font(Typography.titleSmall)
                    .foregroundStyle(Theme.textSecondary)
            }
            
            // Slider 選擇器
            VStack(spacing: Spacing.sm) {
                Slider(
                    value: Binding(
                        get: { Double(viewModel.maxPlayers) },
                        set: { viewModel.maxPlayers = Int($0) }
                    ),
                    in: Double(viewModel.minPlayers)...Double(viewModel.maxPlayersLimit),
                    step: 1
                )
                .tint(Theme.lotusColor)
                
                // 範圍標示
                HStack {
                    Text("\(viewModel.minPlayers) 人")
                        .font(Typography.labelLarge)
                        .foregroundStyle(Theme.textTertiary)
                    Spacer()
                    Text("\(viewModel.maxPlayersLimit) 人")
                        .font(Typography.labelLarge)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .padding(Spacing.lg)
            .background(Theme.backgroundSecondary)
            .clipShape(RoundedRectangle(cornerRadius: Constants.cornerRadius))
        }
    }
    
    // MARK: - Error View
    
    private func errorView(_ message: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "exclamationmark.circle.fill")
            Text(message)
        }
        .font(Typography.bodyMedium)
        .foregroundStyle(Theme.error)
        .padding(.top, Spacing.md)
    }
    
    // MARK: - Create Button
    
    private var createButton: some View {
        Button {
            Task { await viewModel.createRoom() }
        } label: {
            HStack(spacing: Spacing.sm) {
                if viewModel.isCreating {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                    Text("建立房間")
                }
            }
            .font(Typography.titleMedium)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: Constants.buttonHeight)
            .background(viewModel.isCreating ? Theme.roninColor : Theme.lotusColor)
            .clipShape(RoundedRectangle(cornerRadius: Constants.cornerRadius))
        }
        .disabled(viewModel.isCreating)
        .accessibilityLabel("建立房間")
        .accessibilityHint("建立最多 \(viewModel.maxPlayers) 人的遊戲房間")
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    CreateRoomSheet(
        viewModel: CreateRoomViewModel(
            createRoomUseCase: CreateRoomUseCase(roomRepository: PreviewRoomRepository()),
            loadCurrentUserUseCase: LoadCurrentUserUseCase(currentUserProvider: PreviewCurrentUserProvider())
        )
    )
}

private struct PreviewCurrentUserProvider: CurrentUserProvider {
    func getCurrentUser() async -> User? {
        .mock()
    }
}

private final class PreviewRoomRepository: RoomRepository, @unchecked Sendable {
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
#endif
