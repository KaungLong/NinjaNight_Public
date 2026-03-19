//
//  PlayerAvatarView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - PlayerAvatarView

/// 玩家頭像元件
/// 顯示玩家名稱、狀態指示，可作為選擇目標
struct PlayerAvatarView: View {

    // MARK: - Properties

    let player: Player
    let isSelectable: Bool
    let isSelected: Bool
    let isCurrentActor: Bool      // 是否為當前行動者（金色脈動邊框）
    let isTargeted: Bool          // 是否被選為攻擊目標（紅色虛線框）
    let isShapeshifterTarget: Bool // 是否曾被百變者選為目標
    let showFaction: Bool
    let showHonorTokens: Bool
    let honorTokenCount: Int?
    let avatarSize: CGFloat
    let onTap: (() -> Void)?

    // MARK: - Initialization

    init(
        player: Player,
        isSelectable: Bool = false,
        isSelected: Bool = false,
        isCurrentActor: Bool = false,
        isTargeted: Bool = false,
        isShapeshifterTarget: Bool = false,
        showFaction: Bool = false,
        showHonorTokens: Bool = false,
        honorTokenCount: Int? = nil,
        avatarSize: CGFloat = 60,
        onTap: (() -> Void)? = nil
    ) {
        self.player = player
        self.isSelectable = isSelectable
        self.isSelected = isSelected
        self.isCurrentActor = isCurrentActor
        self.isTargeted = isTargeted
        self.isShapeshifterTarget = isShapeshifterTarget
        self.showFaction = showFaction
        self.showHonorTokens = showHonorTokens
        self.honorTokenCount = honorTokenCount
        self.avatarSize = avatarSize
        self.onTap = onTap
    }

    // MARK: - Body
    
    // 當前行動者脈動動畫
    @State private var isPulsing = false

    var body: some View {
        VStack(spacing: Spacing.xs) {
            // 頭像
            ZStack {
                // 當前行動者脈動效果（底層光暈）
                if isCurrentActor && player.isAlive {
                    Circle()
                        .stroke(Color.yellow, lineWidth: 4)
                        .frame(width: avatarSize + 8, height: avatarSize + 8)
                        .scaleEffect(isPulsing ? 1.2 : 1.0)
                        .opacity(isPulsing ? 0.0 : 0.8)
                        .animation(
                            Animation.easeInOut(duration: 1.0).repeatForever(autoreverses: false),
                            value: isPulsing
                        )
                }
                
                // 被選為目標紅色虛線框
                if isTargeted && player.isAlive {
                    Circle()
                        .stroke(Color.red, style: StrokeStyle(lineWidth: 3, dash: [6, 3]))
                        .frame(width: avatarSize + 12, height: avatarSize + 12)
                }
                
                // 背景圓
                Circle()
                    .fill(backgroundGradient)
                    .frame(width: avatarSize, height: avatarSize)

                // 外框
                Circle()
                    .stroke(borderColor, lineWidth: borderLineWidth)
                    .frame(width: avatarSize, height: avatarSize)

                // 頭像內容
                if player.isAlive {
                    playerEmoji
                } else {
                    deadIcon
                }

                // 狀態徽章
                if player.isAlive {
                    statusBadge
                        .offset(x: avatarSize / 2 - 8, y: -avatarSize / 2 + 8)
                }

                // 陣營標記（顯示流派和編號）
                if showFaction, let factionCard = player.factionCard {
                    factionBadge(factionCard)
                        .offset(x: -avatarSize / 2 + 8, y: -avatarSize / 2 + 8)
                }

                // 榮譽標記徽章（始終顯示以便騙徒玩家決策）
                if showHonorTokens, let count = honorTokenCount {
                    HonorTokenBadge(count: count, totalScore: nil)
                        .offset(x: 0, y: avatarSize / 2 + 4)
                }
                
                // 目標圖示
                if isTargeted && player.isAlive {
                    Image(systemName: "target")
                        .font(.system(size: avatarSize * 0.3, weight: .bold))
                        .foregroundStyle(Color.red)
                        .offset(x: avatarSize / 2 - 4, y: avatarSize / 2 - 4)
                }
                
                // 百變者目標標記
                if isShapeshifterTarget && player.isAlive {
                    Text("🔄")
                        .font(.system(size: avatarSize * 0.25))
                        .offset(x: -avatarSize / 2 + 4, y: avatarSize / 2 - 4)
                }
            }
            .scaleEffect(isSelected ? 1.15 : (!player.isAlive ? 0.85 : 1.0))
            .saturation(player.isAlive ? 1.0 : 0.0)
            .shadow(
                color: shadowColor,
                radius: isSelected ? 15 : 10
            )
            .animation(Theme.springAnimation, value: isSelected)
            .onAppear {
                if isCurrentActor {
                    isPulsing = true
                }
            }
            .onChange(of: isCurrentActor) { _, newValue in
                isPulsing = newValue
            }

            // 名稱
            Text(player.displayName)
                .font(Typography.captionMedium)
                .fontWeight(isSelected || isCurrentActor ? .bold : .regular)
                .foregroundStyle(nameColor)
                .strikethrough(!player.isAlive, color: Color.red.opacity(0.7))
                .lineLimit(1)
        }
        .opacity(avatarOpacity)
        .onTapGesture {
            if isSelectable {
                HapticManager.selection()
                onTap?()
            }
        }
        .accessibilityLabel("玩家 \(player.displayName)\(player.isAlive ? "" : "，已陣亡")")
        .accessibilityHint(isSelectable ? "點擊選擇此玩家為目標" : "")
    }
    
    // MARK: - Computed Properties
    
    private var borderLineWidth: CGFloat {
        if isCurrentActor { return 3 }
        if isSelected { return 3 }
        return 2
    }
    
    private var shadowColor: Color {
        if isCurrentActor { return Color.yellow.opacity(0.6) }
        if isSelected { return Theme.accent.opacity(0.5) }
        return .clear
    }
    
    private var nameColor: Color {
        if !player.isAlive { return Theme.textTertiary }
        if isCurrentActor { return Color.yellow }
        return Theme.textPrimary
    }
    
    private var avatarOpacity: Double {
        if !player.isAlive { return 0.5 }
        if isSelectable { return 1.0 }
        return 0.8
    }
    
    // MARK: - Subviews
    
    private var backgroundGradient: LinearGradient {
        if !player.isAlive {
            return LinearGradient(
                colors: [Color.gray.opacity(0.3), Color.gray.opacity(0.5)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        
        if let faction = player.factionCard?.faction {
            return LinearGradient(
                colors: [Theme.color(for: faction).opacity(0.3), Theme.color(for: faction).opacity(0.5)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        
        return LinearGradient(
            colors: [Color.purple.opacity(0.3), Color.indigo.opacity(0.5)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    private var borderColor: Color {
        if isSelected {
            return Theme.accent
        }
        if !player.isAlive {
            return Color.gray.opacity(0.5)
        }
        if let faction = player.factionCard?.faction {
            return Theme.color(for: faction)
        }
        return Color.white.opacity(0.5)
    }
    
    private var playerEmoji: some View {
        Text(GameEmoji.ninja)
            .font(.system(size: 28))
    }
    
    private var deadIcon: some View {
        Image(systemName: "xmark")
            .font(.system(size: 24, weight: .bold))
            .foregroundStyle(Color.red.opacity(0.7))
    }
    
    @ViewBuilder
    private var statusBadge: some View {
        switch player.status {
        case .waiting:
            Circle()
                .fill(Color.yellow)
                .frame(width: 12, height: 12)
                .overlay(
                    Circle().stroke(Color.white, lineWidth: 1)
                )
        case .acted:
            Circle()
                .fill(Color.green)
                .frame(width: 12, height: 12)
                .overlay(
                    Image(systemName: "checkmark")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundStyle(.white)
                )
        case .dead:
            Circle()
                .fill(Color.gray)
                .frame(width: 12, height: 12)
                .overlay(
                    Image(systemName: "xmark")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundStyle(.white)
                )
        }
    }
    
    private func factionBadge(_ factionCard: FactionCard) -> some View {
        let faction = factionCard.faction
        let number = factionCard.number
        
        return HStack(spacing: 1) {
            // 流派 Emoji
            Text(faction.emoji)
                .font(.system(size: 10))
            
            // 編號（浪人不顯示編號）
            if faction != .ronin {
                Text("#\(number)")
                    .font(.system(size: 9, weight: .bold))
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(
            Capsule()
                .fill(Theme.color(for: faction).opacity(0.9))
        )
    }
    
    @ViewBuilder
    private func factionIcon(_ faction: Faction) -> some View {
        switch faction {
        case .lotus:
            Image(systemName: "leaf.fill")
        case .crane:
            Image(systemName: "bird.fill")
        case .ronin:
            Image(systemName: "person.fill.questionmark")
        }
    }
}

// MARK: - Preview

#if DEBUG
struct PlayerAvatarView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            // Normal Player
            PlayerAvatarView(
                player: Player.mock(id: "1", displayName: "忍者小明", isHost: false)
            )
            
            // Selected Player
            PlayerAvatarView(
                player: Player.mock(id: "1", displayName: "忍者小明", isHost: false),
                isSelectable: true,
                isSelected: true
            )
            
            // Dead Player
            PlayerAvatarView(player: makeDeadPlayer())
            
            // Player with Faction
            PlayerAvatarView(
                player: makePlayerWithFaction(),
                showFaction: true
            )
        }
        .padding()
        .background(Color.black.opacity(0.8))
    }
    
    static func makeDeadPlayer() -> Player {
        var player = Player.mock(id: "1", displayName: "已死亡", isHost: false)
        player.isAlive = false
        return player
    }
    
    static func makePlayerWithFaction() -> Player {
        var player = Player.mock(id: "1", displayName: "蓮花忍者", isHost: false)
        player.factionCard = FactionCard(faction: .lotus, number: 1)
        return player
    }
}
#endif
