//
//  PlayerProgressGrid.swift
//  NinjaNight
//
//  玩家進度網格 - 顯示玩家完成狀態
//  使用 LazyVGrid 支援 4~11 人顯示
//

import SwiftUI

// MARK: - PlayerProgressGrid

/// 玩家進度網格視圖
/// 自適應 6 列 Grid，支持 4~11 人（最多 2 行）
struct PlayerProgressGrid: View {
    let players: [Player]
    let completedIds: Set<String>
    let waitingIds: Set<String>
    
    private let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: 6)
    
    var body: some View {
        VStack(spacing: Spacing.xs) {
            Text("\(completedIds.count)/\(players.count) 玩家已確認")
                .font(Typography.captionLarge)
                .foregroundColor(Theme.textTertiary)
            
            LazyVGrid(columns: columns, spacing: Spacing.xs) {
                ForEach(players, id: \.id) { player in
                    PlayerProgressAvatar(
                        player: player,
                        isCompleted: completedIds.contains(player.id),
                        isWaiting: waitingIds.contains(player.id)
                    )
                }
            }
            .padding(.horizontal, Spacing.md)
        }
    }
}

// MARK: - Player Progress Avatar

/// 單個玩家進度頭像
struct PlayerProgressAvatar: View {
    let player: Player
    let isCompleted: Bool
    let isWaiting: Bool
    
    private enum Constants {
        static let avatarSize: CGFloat = 40
        static let badgeSize: CGFloat = 14
        static let badgeOffset: CGFloat = 14
    }
    
    var body: some View {
        VStack(spacing: Spacing.xxs) {
            ZStack {
                // 頭像背景
                Circle()
                    .fill(isCompleted ? Theme.success.opacity(0.3) : Theme.backgroundTertiary)
                    .frame(width: Constants.avatarSize, height: Constants.avatarSize)
                
                // 頭像文字
                Text(String(player.displayName.prefix(1)))
                    .font(Typography.labelLarge)
                    .foregroundColor(Theme.textPrimary)
                
                // 狀態指示器
                if isCompleted {
                    Circle()
                        .fill(Theme.success)
                        .frame(width: Constants.badgeSize, height: Constants.badgeSize)
                        .overlay(
                            Image(systemName: "checkmark")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(Theme.textPrimary)
                        )
                        .offset(x: Constants.badgeOffset, y: Constants.badgeOffset)
                } else if isWaiting {
                    Circle()
                        .fill(Theme.tricksterColor)
                        .frame(width: Constants.badgeSize, height: Constants.badgeSize)
                        .overlay(
                            ProgressView()
                                .scaleEffect(0.4)
                                .tint(Theme.accent)
                        )
                        .offset(x: Constants.badgeOffset, y: Constants.badgeOffset)
                }
            }
            
            // 玩家名稱
            Text(player.displayName)
                .font(Typography.captionSmall)
                .foregroundColor(isCompleted ? Theme.success : Theme.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: Constants.avatarSize + Spacing.sm)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(player.displayName), \(isCompleted ? "已確認" : isWaiting ? "等待中" : "未確認")")
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        NNBackground()
        PlayerProgressGrid(
            players: (1...11).map { i in
                Player(id: "\(i)", userId: "\(i)", displayName: "Player \(i)")
            },
            completedIds: ["1", "2", "3", "4", "5", "6", "7"],
            waitingIds: ["8", "9", "10", "11"]
        )
    }
}
#endif
