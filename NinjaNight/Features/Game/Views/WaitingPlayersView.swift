//
//  WaitingPlayersView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/27.
//

import SwiftUI

// MARK: - WaitingPlayersView

/// 等待玩家狀態視圖
/// 顯示哪些玩家已提交、哪些尚未提交
struct WaitingPlayersView: View {

    // MARK: - Properties

    let players: [Player]
    let submittedPlayerIds: Set<String>
    let title: String

    // MARK: - Computed Properties

    var submittedPlayers: [Player] {
        players.filter { submittedPlayerIds.contains($0.id) }
    }

    var waitingPlayers: [Player] {
        players.filter { !submittedPlayerIds.contains($0.id) }
    }

    var progress: Double {
        guard !players.isEmpty else { return 0 }
        return Double(submittedPlayerIds.count) / Double(players.count)
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: Spacing.sm) {
            // 標題與進度
            HStack {
                Text(title)
                    .font(Typography.captionLarge)
                    .foregroundStyle(.white.opacity(0.7))

                Spacer()

                Text("\(submittedPlayerIds.count)/\(players.count)")
                    .font(Typography.captionLarge)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.accent)
            }

            // 進度條
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.1))
                        .frame(height: 6)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: [Theme.accent, Theme.success],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * progress, height: 6)
                        .animation(.spring(), value: progress)
                }
            }
            .frame(height: 6)

            // 玩家狀態列表
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    ForEach(players) { player in
                        playerStatusBadge(player: player)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .padding(Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        )
    }

    // MARK: - Player Badge

    private func playerStatusBadge(player: Player) -> some View {
        let isSubmitted = submittedPlayerIds.contains(player.id)

        return VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(isSubmitted ? Theme.success.opacity(0.3) : Color.white.opacity(0.1))
                    .frame(width: 36, height: 36)

                if isSubmitted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.success)
                } else {
                    ProgressView()
                        .scaleEffect(0.6)
                        .tint(.white.opacity(0.5))
                }
            }
            .overlay(
                Circle()
                    .stroke(isSubmitted ? Theme.success : Color.clear, lineWidth: 2)
            )

            Text(player.displayName)
                .font(.system(size: 10))
                .foregroundStyle(isSubmitted ? .white : .white.opacity(0.5))
                .lineLimit(1)
                .frame(width: 50)
        }
        .animation(.spring(), value: isSubmitted)
    }
}

// MARK: - Compact Waiting View

/// 簡潔版等待提示（用於標題欄等空間受限的地方）
struct CompactWaitingView: View {

    let waitingCount: Int
    let totalCount: Int

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ProgressView()
                .scaleEffect(0.7)
                .tint(.white)

            Text("等待 \(waitingCount) 人")
                .font(Typography.captionLarge)
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(
            Capsule()
                .fill(Color.orange.opacity(0.2))
        )
    }
}

// MARK: - Preview

#Preview("Waiting Players View") {
    let players: [Player] = [
        Player(id: "p1", userId: "u1", displayName: "玩家一", isHost: true, isReady: true),
        Player(id: "p2", userId: "u2", displayName: "玩家二", isHost: false, isReady: true),
        Player(id: "p3", userId: "u3", displayName: "玩家三", isHost: false, isReady: true),
        Player(id: "p4", userId: "u4", displayName: "玩家四", isHost: false, isReady: true)
    ]

    return VStack(spacing: Spacing.lg) {
        WaitingPlayersView(
            players: players,
            submittedPlayerIds: ["p1", "p2"],
            title: "輪抽進度"
        )

        WaitingPlayersView(
            players: players,
            submittedPlayerIds: ["p1", "p2", "p3", "p4"],
            title: "輪抽進度"
        )

        CompactWaitingView(waitingCount: 2, totalCount: 4)
    }
    .padding()
    .background(Color(hex: "#1A0F2E"))
}
