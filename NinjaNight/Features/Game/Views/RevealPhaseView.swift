//
//  RevealPhaseView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import SwiftUI

// MARK: - RevealPhaseView

/// 揭示階段視圖
/// 顯示所有存活玩家的流派牌揭示動畫
struct RevealPhaseView: View {

    // MARK: - Properties

    let gameState: GameState?
    let onComplete: () -> Void

    // MARK: - State

    @State private var revealedPlayerIds: Set<String> = []
    @State private var showWinnerBanner = false
    @State private var animationPhase: RevealAnimationPhase = .preparing

    // MARK: - Body

    var body: some View {
        VStack(spacing: Spacing.lg) {
            // 標題
            headerView
                .padding(.top, Spacing.xl)

            Spacer()

            // 玩家卡片網格
            playerCardsGrid
                .padding(.horizontal, Spacing.md)

            Spacer()

            // 統計資訊
            if animationPhase == .complete {
                factionSummary
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // 繼續按鈕
            if animationPhase == .complete {
                continueButton
                    .padding(.bottom, Spacing.xl)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: animationPhase)
        .task {
            await startRevealAnimation()
        }
    }

    // MARK: - Header

    private var headerView: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: "eye.fill")
                .font(.system(size: 40))
                .foregroundStyle(Theme.accent)
                .symbolEffect(.pulse, options: .repeating)

            Text("揭示階段")
                .font(Typography.headlineLarge)
                .fontWeight(.bold)
                .foregroundStyle(.white)

            Text(animationPhase.description)
                .font(Typography.bodyMedium)
                .foregroundStyle(.white.opacity(0.7))
        }
    }

    // MARK: - Player Cards Grid

    private var playerCardsGrid: some View {
        let columns = [
            GridItem(.flexible()),
            GridItem(.flexible()),
            GridItem(.flexible())
        ]

        return LazyVGrid(columns: columns, spacing: Spacing.md) {
            ForEach(alivePlayers) { player in
                revealCard(for: player)
            }
        }
    }

    private func revealCard(for player: Player) -> some View {
        let isRevealed = revealedPlayerIds.contains(player.id)

        return VStack(spacing: Spacing.xs) {
            // 流派卡片
            ZStack {
                // 卡片背面
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#4A3575"), Color(hex: "#2D1B4E")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                    .overlay(
                        Text(GameEmoji.ninja)
                            .font(.system(size: 30))
                            .opacity(isRevealed ? 0 : 1)
                    )
                    .opacity(isRevealed ? 0 : 1)
                    .rotation3DEffect(
                        .degrees(isRevealed ? 90 : 0),
                        axis: (x: 0, y: 1, z: 0)
                    )

                // 卡片正面（流派）
                if let factionCard = player.factionCard, isRevealed {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Theme.color(for: factionCard.faction).opacity(0.3))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Theme.color(for: factionCard.faction), lineWidth: 2)
                        )
                        .overlay(
                            VStack(spacing: 4) {
                                Text(factionCard.faction.emoji)
                                    .font(.system(size: 28))
                                Text(factionCard.faction.displayName)
                                    .font(Typography.captionSmall)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.white)
                                Text("#\(factionCard.number)")
                                    .font(Typography.captionSmall)
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                        )
                        .rotation3DEffect(
                            .degrees(isRevealed ? 0 : -90),
                            axis: (x: 0, y: 1, z: 0)
                        )
                }
            }
            .frame(width: 80, height: 110)
            .animation(.spring(response: 0.5, dampingFraction: 0.7), value: isRevealed)

            // 玩家名稱
            Text(player.displayName)
                .font(Typography.captionSmall)
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)

            // 死亡標記
            if !player.isAlive {
                Text("💀 陣亡")
                    .font(.system(size: 10))
                    .foregroundStyle(.red)
            }
        }
    }

    // MARK: - Faction Summary

    private var factionSummary: some View {
        HStack(spacing: Spacing.xl) {
            factionCount(faction: .lotus)
            factionCount(faction: .crane)
            factionCount(faction: .ronin)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.1))
        )
    }

    private func factionCount(faction: Faction) -> some View {
        let count = alivePlayers.filter { $0.factionCard?.faction == faction }.count

        return VStack(spacing: Spacing.xxs) {
            Text(faction.emoji)
                .font(.system(size: 24))
            Text("\(count) 人存活")
                .font(Typography.captionSmall)
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    // MARK: - Continue Button

    private var continueButton: some View {
        Button {
            onComplete()
        } label: {
            HStack(spacing: Spacing.sm) {
                Text("查看結果")
                Image(systemName: "arrow.right")
            }
            .font(Typography.bodyLarge)
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.md)
            .background(
                LinearGradient(
                    colors: [Theme.accent, Theme.accent.opacity(0.7)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .padding(.horizontal, Spacing.xl)
    }

    // MARK: - Helpers

    private var alivePlayers: [Player] {
        gameState?.players.filter { $0.isAlive } ?? []
    }

    // MARK: - Animation

    private func startRevealAnimation() async {
        animationPhase = .revealing

        // 依序揭示每個玩家
        for player in alivePlayers {
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation {
                _ = revealedPlayerIds.insert(player.id)
            }
        }

        // 完成
        try? await Task.sleep(for: .seconds(0.5))
        animationPhase = .complete
    }
}

// MARK: - RevealAnimationPhase

private enum RevealAnimationPhase {
    case preparing
    case revealing
    case complete

    var description: String {
        switch self {
        case .preparing: return "準備揭示..."
        case .revealing: return "揭示存活者的流派牌"
        case .complete: return "揭示完成"
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Reveal Phase") {
    RevealPhaseView(
        gameState: GameState.mock(phase: .reveal, playerCount: 6),
        onComplete: {}
    )
    .background(
        LinearGradient(
            colors: [
                Color(hex: "#0F0A1A"),
                Color(hex: "#1A0F2E"),
                Color(hex: "#2D1B4E")
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    )
}
#endif
