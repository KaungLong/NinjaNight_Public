//
//  ResultView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import SwiftUI

// MARK: - ResultView

/// 遊戲結算畫面
/// 顯示獲勝陣營、存活玩家、榮譽標記獎勵
struct ResultView: View {

    // MARK: - Properties

    let winner: Faction
    let gameState: GameState?
    let currentPlayerId: String?
    let onContinue: (() -> Void)?
    let onExit: (() -> Void)?

    // MARK: - State

    @State private var showContent = false
    @State private var showPlayers = false
    @State private var showRewards = false
    @State private var confettiCounter = 0

    // MARK: - Body

    var body: some View {
        ZStack {
            // 背景
            backgroundView

            // 主要內容
            ScrollView {
                VStack(spacing: Spacing.xl) {
                    // 勝利標題
                    victoryHeader
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : -50)

                    // 玩家結果
                    if let state = gameState {
                        playersSection(state: state)
                            .opacity(showPlayers ? 1 : 0)
                            .offset(y: showPlayers ? 0 : 30)
                    }

                    // 榮譽標記獎勵
                    rewardsSection
                        .opacity(showRewards ? 1 : 0)
                        .offset(y: showRewards ? 0 : 30)

                    // 按鈕區
                    buttonsSection
                        .opacity(showRewards ? 1 : 0)
                }
                .padding()
            }

            // 慶祝特效
            if showContent {
                celebrationEffect
            }
        }
        .onAppear {
            startAnimations()
        }
    }

    // MARK: - Background

    private var backgroundView: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: "#0F0A1A"),
                    Theme.color(for: winner).opacity(0.2),
                    Color(hex: "#1A0F2E")
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // 放射狀光線
            RadialGradient(
                colors: [Theme.color(for: winner).opacity(0.3), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 400
            )
            .ignoresSafeArea()
        }
    }

    // MARK: - Victory Header

    private var victoryHeader: some View {
        VStack(spacing: Spacing.md) {
            // 勝利圖示
            ZStack {
                // 光環
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(Theme.color(for: winner).opacity(0.3 - Double(i) * 0.1), lineWidth: 2)
                        .frame(width: CGFloat(100 + i * 30), height: CGFloat(100 + i * 30))
                }

                // 主圖示
                Text(winner.emoji)
                    .font(.system(size: 80))
                    .shadow(color: Theme.color(for: winner).opacity(0.5), radius: 20)
            }

            // 勝利文字
            Text("\(winner.displayName) 勝利！")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, Theme.color(for: winner)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // 副標題
            Text(victorySubtitle)
                .font(Typography.bodyLarge)
                .foregroundStyle(.white.opacity(0.7))
        }
    }

    private var victorySubtitle: String {
        switch winner {
        case .lotus:
            return "蓮花派的忍者們成功達成任務！"
        case .crane:
            return "仙鶴派的忍者們技高一籌！"
        case .ronin:
            return "浪人在混亂中成為最後的贏家！"
        }
    }

    // MARK: - Players Section

    private func playersSection(state: GameState) -> some View {
        VStack(spacing: Spacing.md) {
            // 區塊標題
            sectionHeader(title: "玩家結果", icon: "person.3.fill")

            // 存活者
            VStack(spacing: Spacing.sm) {
                Text("存活者")
                    .font(Typography.captionLarge)
                    .foregroundStyle(Theme.success)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: Spacing.md) {
                    ForEach(state.alivePlayers) { player in
                        playerResultCard(player: player, isWinner: isWinner(player))
                    }
                }
            }

            // 死亡者
            if !state.deadPlayers.isEmpty {
                VStack(spacing: Spacing.sm) {
                    Text("陣亡者")
                        .font(Typography.captionLarge)
                        .foregroundStyle(.red.opacity(0.8))

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: Spacing.md) {
                        ForEach(state.deadPlayers) { player in
                            playerResultCard(player: player, isWinner: isWinner(player))
                        }
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        )
    }

    private func playerResultCard(player: Player, isWinner: Bool) -> some View {
        VStack(spacing: 4) {
            // 頭像
            ZStack {
                Circle()
                    .fill(player.isAlive ? Theme.color(for: player.factionCard?.faction ?? .lotus).opacity(0.3) : Color.gray.opacity(0.3))
                    .frame(width: 50, height: 50)

                Text(player.isAlive ? GameEmoji.ninja : GameEmoji.skull)
                    .font(.system(size: 24))

                // 獲勝標記
                if isWinner {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Color(hex: "#FFD700"))
                        .offset(y: -25)
                }
            }

            // 名稱
            Text(player.displayName)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(player.isAlive ? 1 : 0.5))
                .lineLimit(1)

            // 陣營
            if let faction = player.factionCard?.faction {
                Text(faction.emoji)
                    .font(.system(size: 14))
            }
        }
        .frame(width: 70)
    }

    private func isWinner(_ player: Player) -> Bool {
        guard let faction = player.factionCard?.faction else { return false }

        // 浪人只要存活就算贏
        if faction == .ronin {
            return player.isAlive
        }

        // 其他陣營看是否為獲勝方
        return faction == winner
    }

    // MARK: - Rewards Section

    private var rewardsSection: some View {
        VStack(spacing: Spacing.md) {
            sectionHeader(title: "榮譽獎勵", icon: "star.fill")

            VStack(spacing: Spacing.sm) {
                // 勝利獎勵說明
                HStack(spacing: Spacing.sm) {
                    Text(GameEmoji.honorToken)
                        .font(.system(size: 24))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("獲勝陣營全員")
                            .font(Typography.bodyMedium)
                            .foregroundStyle(.white)

                        Text("各獲得 1 枚榮譽標記")
                            .font(Typography.captionLarge)
                            .foregroundStyle(.white.opacity(0.7))
                    }

                    Spacer()

                    Text("+1")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Color(hex: "#FFD700"))
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(hex: "#FFD700").opacity(0.1))
                )

                // 當前玩家獎勵
                if let playerId = currentPlayerId,
                   let state = gameState,
                   let currentPlayer = state.player(byId: playerId) {
                    currentPlayerReward(player: currentPlayer)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        )
    }

    private func currentPlayerReward(player: Player) -> some View {
        let didWin = isWinner(player)

        return HStack(spacing: Spacing.sm) {
            Text(didWin ? "🎉" : "😔")
                .font(.system(size: 24))

            VStack(alignment: .leading, spacing: 2) {
                Text("你的結果")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(.white)

                Text(didWin ? "恭喜！你獲得了榮譽標記" : "本局未能獲得獎勵")
                    .font(Typography.captionLarge)
                    .foregroundStyle(.white.opacity(0.7))
            }

            Spacer()

            if didWin {
                HonorTokenView(token: HonorToken(value: .three), showValue: false, size: .medium)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(didWin ? Theme.success.opacity(0.1) : Color.gray.opacity(0.1))
        )
    }

    // MARK: - Buttons Section

    /// 檢查是否有玩家達到最終勝利（10 分以上）
    private var finalWinner: Player? {
        gameState?.players.first { $0.honorPoints >= 10 }
    }

    private var buttonsSection: some View {
        VStack(spacing: Spacing.md) {
            // 如果有最終勝利者，顯示不同的按鈕
            if let finalWinner = finalWinner {
                // 最終勝利提示
                VStack(spacing: Spacing.sm) {
                    Text("🏆 最終勝利！")
                        .font(Typography.headlineMedium)
                        .fontWeight(.bold)
                        .foregroundStyle(Color(hex: "#FFD700"))

                    Text("\(finalWinner.displayName) 獲得 \(finalWinner.honorPoints) 分")
                        .font(Typography.bodyLarge)
                        .foregroundStyle(.white)
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(hex: "#FFD700").opacity(0.1))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color(hex: "#FFD700").opacity(0.5), lineWidth: 2)
                        )
                )
            } else {
                // 繼續遊戲
                Button {
                    onContinue?()
                } label: {
                    HStack {
                        Image(systemName: "play.fill")
                        Text("下一局")
                    }
                    .font(Typography.bodyLarge)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.md)
                    .background(
                        LinearGradient(
                            colors: [Theme.color(for: winner), Theme.color(for: winner).opacity(0.7)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            // 返回大廳
            Button {
                onExit?()
            } label: {
                HStack {
                    Image(systemName: "house.fill")
                    Text("返回大廳")
                }
                .font(Typography.bodyMedium)
                .foregroundStyle(.white.opacity(0.8))
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.md)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.3), lineWidth: 1)
                )
            }
        }
        .padding(.top, Spacing.md)
    }

    // MARK: - Helper Views

    private func sectionHeader(title: String, icon: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(Theme.color(for: winner))
            Text(title)
                .font(Typography.bodyLarge)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
            Spacer()
        }
    }

    private var celebrationEffect: some View {
        GeometryReader { geo in
            ForEach(0..<20, id: \.self) { i in
                Text(["🎉", "✨", "🌟", "⭐️", "🎊"][i % 5])
                    .font(.system(size: CGFloat.random(in: 16...28)))
                    .position(
                        x: CGFloat.random(in: 0...geo.size.width),
                        y: CGFloat.random(in: 0...geo.size.height)
                    )
                    .opacity(Double.random(in: 0.3...0.7))
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Animations

    private func startAnimations() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.2)) {
            showContent = true
        }

        withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.6)) {
            showPlayers = true
        }

        withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(1.0)) {
            showRewards = true
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Lotus Victory") {
    ResultView(
        winner: .lotus,
        gameState: GameState.mock(phase: .finished, playerCount: 6),
        currentPlayerId: nil,
        onContinue: {},
        onExit: {}
    )
}

#Preview("Crane Victory") {
    ResultView(
        winner: .crane,
        gameState: GameState.mock(phase: .finished, playerCount: 4),
        currentPlayerId: nil,
        onContinue: {},
        onExit: {}
    )
}

#Preview("Ronin Victory") {
    ResultView(
        winner: .ronin,
        gameState: nil,
        currentPlayerId: nil,
        onContinue: {},
        onExit: {}
    )
}
#endif
