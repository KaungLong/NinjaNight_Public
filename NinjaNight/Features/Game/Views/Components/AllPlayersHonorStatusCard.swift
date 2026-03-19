//
//  AllPlayersHonorStatusCard.swift
//  NinjaNight
//
//  顯示所有玩家的榮譽標記數量狀態（列表式）
//

import SwiftUI

// MARK: - AllPlayersHonorStatusCard

/// 所有玩家榮譽標記狀態卡片
/// 列表式顯示每位玩家的標記數量
struct AllPlayersHonorStatusCard: View {
    
    let players: [Player]
    let tokenCounts: [String: Int]
    let currentPlayerId: String
    let drawnTokens: [String: HonorToken]
    
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Text(GameEmoji.honorToken)
                    .font(Typography.titleSmall)
                Text("玩家榮譽標記")
                    .font(Typography.titleSmall)
                    .foregroundStyle(Theme.textPrimary)
                if !drawnTokens.isEmpty {
                    Text("本輪新增 \(drawnTokens.count)")
                        .font(Typography.labelSmall)
                        .foregroundStyle(Theme.honorTokenColor)
                        .padding(.horizontal, Spacing.xs)
                        .padding(.vertical, Spacing.xxs)
                        .background(
                            Capsule()
                                .fill(Theme.honorTokenColor.opacity(0.16))
                        )
                }
                
                Spacer()
            }
            
            ScrollView {
                VStack(spacing: Spacing.xs) {
                    ForEach(sortedPlayers, id: \.id) { player in
                        PlayerHonorRow(
                            player: player,
                            tokenCount: tokenCounts[player.id] ?? 0,
                            isCurrentPlayer: player.id == currentPlayerId,
                            receivedToken: drawnTokens[player.id]
                        )
                    }
                }
            }
        }
        .padding(Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                .fill(Theme.cardBackground)
        )
    }
    
    private var sortedPlayers: [Player] {
        players.sorted { p1, p2 in
            let c1 = tokenCounts[p1.id] ?? 0
            let c2 = tokenCounts[p2.id] ?? 0
            if c1 != c2 {
                return c1 > c2
            }
            if p1.id == currentPlayerId { return true }
            if p2.id == currentPlayerId { return false }
            return p1.displayName < p2.displayName
        }
    }
}

// MARK: - PlayerHonorRow

/// 單個玩家的榮譽標記行
struct PlayerHonorRow: View {
    
    let player: Player
    let tokenCount: Int
    let isCurrentPlayer: Bool
    let receivedToken: HonorToken?
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulseHighlight = false
    private var pulseDuration: TimeInterval { AppConfigStore.shared.scoringHonorRowPulseDuration }
    
    private var hasNewRoundToken: Bool {
        receivedToken != nil
    }
    
    var body: some View {
        HStack(spacing: Spacing.sm) {
            ZStack {
                Circle()
                    .fill(avatarColor)
                    .frame(width: 36, height: 36)
                
                Text(player.displayName.prefix(1).uppercased())
                    .font(Typography.labelLarge)
                    .foregroundStyle(Theme.textPrimary)
                
                if !player.isAlive {
                    Circle()
                        .stroke(Theme.error, lineWidth: 2)
                        .frame(width: 36, height: 36)
                }
            }
            
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                HStack(spacing: Spacing.xxs) {
                    Text(player.displayName)
                        .font(isCurrentPlayer ? Typography.labelLarge : Typography.labelMedium)
                        .foregroundStyle(player.isAlive ? Theme.textPrimary : Theme.textTertiary)
                    
                    if isCurrentPlayer {
                        Text("(你)")
                            .font(Typography.captionMedium)
                            .foregroundStyle(Theme.honorTokenColor)
                    }
                }
                
                if let factionCard = player.factionCard {
                    Text(factionCard.faction.displayName)
                        .font(Typography.captionMedium)
                        .foregroundStyle(Theme.color(for: factionCard.faction).opacity(0.9))
                }
                
                if hasNewRoundToken {
                    Text("本輪獲得榮譽標記")
                        .font(Typography.captionMedium)
                        .foregroundStyle(Theme.honorTokenColor)
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: Spacing.xxs) {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "rosette")
                        .font(Typography.bodySmall)
                        .foregroundStyle(Theme.honorTokenColor)
                    
                    if tokenCount > 0 {
                        Text("\(tokenCount)")
                            .font(Typography.labelLarge)
                            .foregroundStyle(Theme.textPrimary)
                    } else {
                        Text("無標記")
                            .font(Typography.captionLarge)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                
                if hasNewRoundToken {
                    HStack(spacing: Spacing.xxs) {
                        Text("NEW")
                            .font(Typography.labelSmall)
                            .foregroundStyle(Theme.backgroundPrimary)
                            .padding(.horizontal, Spacing.xxs)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(Theme.honorTokenColor)
                            )
                        
                        if isCurrentPlayer, let receivedToken {
                            Text("\(receivedToken.value.rawValue)分")
                                .font(Typography.captionLarge)
                                .foregroundStyle(Theme.honorTokenColor)
                        } else {
                            Text("獲得榮譽標記")
                                .font(Typography.captionMedium)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(rowBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .stroke(rowBorder, lineWidth: hasNewRoundToken ? 1.2 : 0.8)
                )
        )
        .opacity(player.isAlive ? 1.0 : 0.6)
        .scaleEffect(hasNewRoundToken && pulseHighlight ? 1.01 : 1.0)
        .shadow(
            color: hasNewRoundToken ? Theme.honorTokenColor.opacity(0.28) : .clear,
            radius: hasNewRoundToken ? 8 : 0
        )
        .onAppear {
            guard hasNewRoundToken, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: pulseDuration).repeatForever(autoreverses: true)) {
                pulseHighlight = true
            }
        }
    }
    
    private var avatarColor: Color {
        if !player.isAlive {
            return Theme.textTertiary.opacity(0.5)
        }
        
        if let factionCard = player.factionCard {
            return Theme.color(for: factionCard.faction).opacity(0.8)
        }
        
        return Theme.info.opacity(0.6)
    }
    
    private var rowBackground: Color {
        if hasNewRoundToken {
            return Theme.honorTokenColor.opacity(isCurrentPlayer ? 0.2 : 0.12)
        }
        if isCurrentPlayer {
            return Theme.accent.opacity(0.12)
        }
        return Theme.backgroundTertiary.opacity(0.28)
    }
    
    private var rowBorder: Color {
        if hasNewRoundToken {
            return Theme.honorTokenColor.opacity(0.65)
        }
        if isCurrentPlayer {
            return Theme.accent.opacity(0.45)
        }
        return Theme.cardBorder.opacity(0.8)
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color(hex: "#1A0F2E").ignoresSafeArea()
        
        ScrollView {
            AllPlayersHonorStatusCard(
                players: [
                    Player.mock(id: "1", displayName: "玩家一", faction: .lotus),
                    Player.mock(id: "2", displayName: "玩家二", faction: .crane),
                    Player.mock(id: "3", displayName: "玩家三", faction: .lotus),
                    Player.mock(id: "4", displayName: "玩家四", faction: .ronin, isAlive: false),
                ],
                tokenCounts: ["1": 2, "2": 0, "3": 3, "4": 1],
                currentPlayerId: "1",
                drawnTokens: [
                    "1": HonorToken(value: .four),
                    "3": HonorToken(value: .two)
                ]
            )
            .padding()
        }
    }
}
#endif
