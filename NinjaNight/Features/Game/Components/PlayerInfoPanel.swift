//
//  PlayerInfoPanel.swift
//  NinjaNight
//
//  全域玩家資訊面板
//  點擊按鈕展開懸浮面板，顯示所有玩家的存活狀態和榮譽分數
//

import SwiftUI

// MARK: - PlayerInfoButton

/// 圓形玩家資訊按鈕（漂浮在畫面左下角）
struct PlayerInfoButton: View {
    @Binding var isExpanded: Bool
    let playerCount: Int
    
    var body: some View {
        Button {
            withAnimation(.spring(response: 0.3)) {
                isExpanded.toggle()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 50, height: 50)
                    .shadow(color: .black.opacity(0.2), radius: 4, x: 0, y: 2)
                
                Image(systemName: "person.3.fill")
                    .font(.body)
                    .foregroundStyle(Theme.accent)
                
                // 玩家數量
                Text("\(playerCount)")
                    .font(.caption2.bold())
                    .foregroundColor(.white)
                    .padding(4)
                    .background(Circle().fill(Theme.craneColor))
                    .offset(x: 18, y: -18)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - PlayerInfoPanel

/// 玩家狀態面板（展開時顯示）
struct PlayerInfoPanel: View {
    let players: [Player]
    let currentPlayerId: String
    let round: Int
    let playerHonorTokens: [String: Int]
    @Binding var isExpanded: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            // 標題區
            HStack {
                Image(systemName: "person.3.fill")
                    .foregroundStyle(Theme.accent)
                Text("玩家狀態 (第\(displayRound)輪)")
                    .font(Typography.labelLarge)
                    .foregroundStyle(Theme.textPrimary)
                
                Spacer()

                Button {
                    withAnimation(.spring(response: 0.3)) {
                        isExpanded = false
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .padding(Spacing.md)
            .background(Theme.backgroundSecondary.opacity(0.95))
            
            Divider()
                .overlay(Theme.textTertiary.opacity(0.3))
            
            // 玩家列表
            ScrollView {
                VStack(spacing: Spacing.xs) {
                    ForEach(sortedPlayers, id: \.id) { player in
                        PlayerInfoRow(
                            player: player,
                            isCurrentPlayer: player.id == currentPlayerId,
                            honorTokenCount: playerHonorTokens[player.id] ?? 0
                        )
                    }
                }
                .padding(Spacing.sm)
            }
        }
        .frame(maxWidth: 280, maxHeight: 360)
        .background(Theme.backgroundSecondary.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusMedium))
        .overlay(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .stroke(Theme.craneColor.opacity(0.2), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
    }
    
    // 排序：當前玩家優先，再按存活 > 死亡，最後按分數高低
    private var sortedPlayers: [Player] {
        players.sorted { a, b in
            if a.id == currentPlayerId { return true }
            if b.id == currentPlayerId { return false }
            if a.isAlive != b.isAlive { return a.isAlive }
            return a.honorPoints > b.honorPoints
        }
    }

    private var displayRound: Int {
        max(round, 1)
    }
}

// MARK: - PlayerInfoRow

/// 單一玩家資訊列
struct PlayerInfoRow: View {
    let player: Player
    let isCurrentPlayer: Bool
    let honorTokenCount: Int
    
    var body: some View {
        HStack(spacing: Spacing.sm) {
            // 存活狀態指示燈
            Circle()
                .fill(player.isAlive ? Theme.success : Theme.error)
                .frame(width: 8, height: 8)
            
            // 頭像
            ZStack {
                Circle()
                    .fill(isCurrentPlayer ? Theme.accent.opacity(0.2) : Theme.backgroundTertiary)
                    .frame(width: 36, height: 36)
                
                Text(String(player.displayName.prefix(1)))
                    .font(Typography.labelLarge)
                    .foregroundStyle(isCurrentPlayer ? Theme.accent : Theme.textPrimary)
            }
            
            // 名稱
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.xxs) {
                    Text(player.displayName)
                        .font(Typography.bodyMedium)
                        .foregroundStyle(player.isAlive ? Theme.textPrimary : Theme.textTertiary)
                        .lineLimit(1)
                    
                    if isCurrentPlayer {
                        Text("(你)")
                            .font(Typography.captionLarge)
                            .foregroundStyle(Theme.accent)
                    }
                }
                
                if !player.isAlive {
                    Text("已陣亡")
                        .font(Typography.captionLarge)
                        .foregroundStyle(Theme.error.opacity(0.8))
                }
            }
            
            Spacer()
            
            // 榮譽標記數量
            HStack(spacing: Spacing.xxs) {
                Image(systemName: "trophy.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.honorTokenColor)
                Text("\(honorTokenCount)")
                    .font(Typography.labelLarge)
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusSmall)
                .fill(isCurrentPlayer ? Theme.accent.opacity(0.08) : Color.clear)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(player.displayName), \(player.isAlive ? "存活" : "已陣亡"), \(honorTokenCount) 個榮譽標記")
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        NNBackground()
        
        VStack {
            Spacer()
            PlayerInfoPanel(
                players: [
                    Player.mock(displayName: "Alice", isHost: true, isAlive: true),
                    Player.mock(displayName: "Bob", isAlive: true),
                    Player.mock(displayName: "Carol", isAlive: false),
                    Player.mock(displayName: "Dave", isAlive: true)
                ],
                currentPlayerId: "",
                round: 2,
                playerHonorTokens: [:],
                isExpanded: .constant(true)
            )
            .padding()
        }
    }
}
#endif
