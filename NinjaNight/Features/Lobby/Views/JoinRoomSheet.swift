//
//  JoinRoomSheet.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - JoinRoomSheet

struct JoinRoomSheet: View {
    
    // MARK: - Constants
    
    private enum Constants {
        static let buttonHeight: CGFloat = 52
        static let cornerRadius: CGFloat = 14
        static let codeLength = 4
        static let codeBoxSize: CGFloat = 56
    }
    
    // MARK: - Properties
    
    @ObservedObject var viewModel: JoinRoomViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isCodeFieldFocused: Bool
    
    var onRoomJoined: ((Room) -> Void)?
    
    // MARK: - Computed
    
    private var codeDigits: [String] {
        var digits = viewModel.roomCode.map { String($0) }
        while digits.count < Constants.codeLength {
            digits.append("")
        }
        return digits
    }
    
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
                    
                    codeInputSection
                    
                    if let error = viewModel.error {
                        errorView(error.localizedDescription)
                    }
                    
                    Spacer()
                    
                    joinButton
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
            .onAppear {
                isCodeFieldFocused = true
            }
            .onChange(of: viewModel.joinedRoom) { _, room in
                if let room = room {
                    onRoomJoined?(room)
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
            Image(systemName: "person.badge.plus.fill")
                .font(.system(size: 40))
                .foregroundStyle(Theme.craneColor)
            
            Text("加入房間")
                .font(Typography.titleLarge)
                .foregroundStyle(Theme.textPrimary)
            
            Text("輸入 \(Constants.codeLength) 位數房間碼")
                .font(Typography.bodySmall)
                .foregroundStyle(Theme.textTertiary)
        }
    }
    
    // MARK: - Code Input
    
    private var codeInputSection: some View {
        VStack(spacing: Spacing.lg) {
            // 隱藏的實際輸入框
            TextField("", text: $viewModel.roomCode)
                .keyboardType(.numberPad)
                .focused($isCodeFieldFocused)
                .opacity(0)
                .frame(height: 0)
            
            // 視覺化數字格子
            HStack(spacing: Spacing.md) {
                ForEach(0..<Constants.codeLength, id: \.self) { index in
                    codeDigitBox(at: index)
                }
            }
            .onTapGesture {
                isCodeFieldFocused = true
            }
            
            // 狀態提示
            if viewModel.isValidCode {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "checkmark.circle.fill")
                    Text("房間碼已完成")
                }
                .font(Typography.labelSmall)
                .foregroundStyle(Theme.success)
            }
        }
    }
    
    // MARK: - Code Digit Box
    
    private func codeDigitBox(at index: Int) -> some View {
        let digit = codeDigits[index]
        let isCurrent = index == viewModel.roomCode.count && isCodeFieldFocused
        
        return ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Theme.backgroundSecondary)
            
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    isCurrent ? Theme.craneColor : Theme.cardBorder,
                    lineWidth: isCurrent ? 2 : 1
                )
            
            if digit.isEmpty {
                if isCurrent {
                    Rectangle()
                        .fill(Theme.craneColor)
                        .frame(width: 2, height: 28)
                }
            } else {
                Text(digit)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .frame(width: Constants.codeBoxSize, height: Constants.codeBoxSize)
    }
    
    // MARK: - Error View
    
    private func errorView(_ message: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "exclamationmark.circle.fill")
            Text(message)
        }
        .font(Typography.bodySmall)
        .foregroundStyle(Theme.error)
        .padding(.top, Spacing.md)
    }
    
    // MARK: - Join Button
    
    private var joinButton: some View {
        Button {
            Task { await viewModel.joinRoom() }
        } label: {
            HStack(spacing: Spacing.sm) {
                if viewModel.isJoining {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "arrow.right.circle.fill")
                    Text("加入房間")
                }
            }
            .font(Typography.bodyLarge)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: Constants.buttonHeight)
            .background(viewModel.isValidCode && !viewModel.isJoining ? Theme.craneColor : Theme.roninColor)
            .clipShape(RoundedRectangle(cornerRadius: Constants.cornerRadius))
        }
        .disabled(!viewModel.isValidCode || viewModel.isJoining)
        .accessibilityLabel("加入房間")
        .accessibilityHint(viewModel.isValidCode ? "加入房間 \(viewModel.roomCode)" : "請先輸入完整房間碼")
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    JoinRoomSheet(
        viewModel: JoinRoomViewModel(
            joinRoomUseCase: JoinRoomUseCase(roomRepository: PreviewJoinRoomRepository()),
            loadCurrentUserUseCase: LoadCurrentUserUseCase(currentUserProvider: PreviewJoinCurrentUserProvider())
        )
    )
}

private struct PreviewJoinCurrentUserProvider: CurrentUserProvider {
    func getCurrentUser() async -> User? {
        .mock()
    }
}

private final class PreviewJoinRoomRepository: RoomRepository, @unchecked Sendable {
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
