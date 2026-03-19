//
//  DealingAnimationView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import SwiftUI

// MARK: - DealingAnimationView

/// 發牌動畫視圖
/// 顯示卡牌從中央飛出分發給各玩家的動畫
struct DealingAnimationView: View {

    // MARK: - Properties

    let players: [Player]
    let onComplete: (() -> Void)?

    /// 玩家數量
    var playerCount: Int { players.count }

    // MARK: - State

    @State private var dealingPhase: DealingPhase = .ready
    @State private var dealtCardIndices: Set<Int> = []
    @State private var showCenterDeck = true
    @State private var cardOffsets: [Int: CGSize] = [:]
    @State private var cardOpacities: [Int: Double] = [:]
    @State private var showPlayerCards: [Int: Bool] = [:]
    @State private var dotAnimationTimer: Timer?

    // MARK: - Constants

    /// 每位玩家發 3 張牌
    private var totalCardsToShow: Int { playerCount * 3 }
    private let dealingDelay: TimeInterval = 0.12

    // MARK: - Body

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // 背景裝飾
                backgroundDecoration

                // 中央牌堆
                if showCenterDeck {
                    centerDeckView
                        .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                }

                // 飛出的卡牌
                ForEach(0..<totalCardsToShow, id: \.self) { index in
                    flyingCard(index: index, in: geometry)
                }

                // 玩家位置指示
                playerPositions(in: geometry)

                // 狀態文字
                statusText
                    .position(x: geometry.size.width / 2, y: geometry.size.height - 80)
            }
        }
        .onAppear {
            startDealingAnimation()
        }
        .onDisappear {
            dotAnimationTimer?.invalidate()
            dotAnimationTimer = nil
        }
    }

    // MARK: - Background

    private var backgroundDecoration: some View {
        ZStack {
            // 放射狀光線
            ForEach(0..<8, id: \.self) { i in
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color.purple.opacity(0.1), Color.clear],
                            startPoint: .center,
                            endPoint: .top
                        )
                    )
                    .frame(width: 4, height: 200)
                    .rotationEffect(.degrees(Double(i) * 45))
                    .opacity(dealingPhase == .dealing ? 1 : 0)
                    .animation(.easeInOut(duration: 0.5).delay(0.2), value: dealingPhase)
            }
        }
    }

    // MARK: - Center Deck

    private var centerDeckView: some View {
        ZStack {
            // 牌堆陰影
            ForEach(0..<5, id: \.self) { i in
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(hex: "#2D1B4E").opacity(0.8))
                    .frame(width: 100, height: 150)
                    .offset(x: CGFloat(i) * 2, y: CGFloat(i) * -2)
            }

            // 頂層卡牌
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#4A3575"), Color(hex: "#2D1B4E")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 100, height: 150)

                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color(hex: "#8B6DC4"), lineWidth: 2)
                    .frame(width: 100, height: 150)

                VStack(spacing: 4) {
                    Text(GameEmoji.ninja)
                        .font(.system(size: 32))
                    Text("忍")
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(Color(hex: "#B8A0D4"))
                }
            }
            .scaleEffect(dealingPhase == .dealing ? 1.0 : 1.1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: dealingPhase)
        }
        .shadow(color: Color.purple.opacity(0.5), radius: 20, x: 0, y: 10)
    }

    // MARK: - Flying Cards

    private func flyingCard(index: Int, in geometry: GeometryProxy) -> some View {
        return ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#4A3575"), Color(hex: "#2D1B4E")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: "#8B6DC4"), lineWidth: 1.5)

            Text(GameEmoji.ninja)
                .font(.system(size: 24))
        }
        .frame(width: 80, height: 120)
        .shadow(color: Color.purple.opacity(0.3), radius: 10)
        .offset(cardOffsets[index] ?? .zero)
        .opacity(cardOpacities[index] ?? 0)
        .rotationEffect(.degrees(Double(index) * 15 - 30))
        .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
    }

    // MARK: - Player Positions

    private func playerPositions(in geometry: GeometryProxy) -> some View {
        ForEach(0..<playerCount, id: \.self) { index in
            let angle = angleForPlayer(index: index, totalPlayers: playerCount)
            let position = positionForPlayer(angle: angle, in: geometry)

            playerSlot(index: index)
                .position(position)
        }
    }

    private func playerSlot(index: Int) -> some View {
        let player = index < players.count ? players[index] : nil

        return VStack(spacing: 4) {
            ZStack {
                // 玩家位置圓圈
                Circle()
                    .fill(playerBackgroundColor(for: player))
                    .frame(width: 50, height: 50)

                Circle()
                    .stroke(
                        showPlayerCards[index] == true ? Color.green : Color.white.opacity(0.3),
                        lineWidth: 2
                    )
                    .frame(width: 50, height: 50)

                // 玩家圖示
                Text(GameEmoji.ninja)
                    .font(.system(size: 24))

                // 收到卡牌指示
                if showPlayerCards[index] == true {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.green)
                        .background(Circle().fill(Color.white).padding(2))
                        .offset(x: 18, y: -18)
                }
            }

            // 玩家名稱
            if let player = player {
                Text(player.displayName)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
                    .frame(maxWidth: 60)
            }
        }
        .animation(.spring(response: 0.3), value: showPlayerCards[index])
    }

    private func playerBackgroundColor(for player: Player?) -> Color {
        guard let faction = player?.factionCard?.faction else {
            return Color.white.opacity(0.1)
        }
        return Theme.color(for: faction).opacity(0.3)
    }

    // MARK: - Status Text

    private var statusText: some View {
        VStack(spacing: Spacing.sm) {
            Text(statusMessage)
                .font(Typography.headlineMedium)
                .fontWeight(.bold)
                .foregroundStyle(.white)

            if dealingPhase == .dealing {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .fill(Color.white)
                            .frame(width: 8, height: 8)
                            .opacity(dotOpacity(for: i))
                    }
                }
            }
        }
    }

    private var statusMessage: String {
        switch dealingPhase {
        case .ready:
            return "準備發牌..."
        case .dealing:
            return "發牌中"
        case .complete:
            return "發牌完成！"
        }
    }

    @State private var dotAnimation = 0

    private func dotOpacity(for index: Int) -> Double {
        let phase = (dotAnimation + index) % 3
        return phase == 0 ? 1.0 : 0.3
    }

    // MARK: - Helper Methods

    private func angleForPlayer(index: Int, totalPlayers: Int) -> Double {
        let baseAngle = -90.0  // 從頂部開始
        let angleStep = 360.0 / Double(totalPlayers)
        return baseAngle + angleStep * Double(index)
    }

    private func positionForPlayer(angle: Double, in geometry: GeometryProxy) -> CGPoint {
        let radius = min(geometry.size.width, geometry.size.height) * 0.35
        let radians = CGFloat(angle * .pi / 180)
        return CGPoint(
            x: geometry.size.width / 2 + cos(radians) * radius,
            y: geometry.size.height / 2 + sin(radians) * radius
        )
    }

    private func targetOffsetForCard(angle: Double, in geometry: GeometryProxy) -> CGSize {
        let radius = min(geometry.size.width, geometry.size.height) * 0.35
        let radians = CGFloat(angle * .pi / 180)
        return CGSize(
            width: cos(radians) * radius,
            height: sin(radians) * radius
        )
    }

    // MARK: - Animation

    private func startDealingAnimation() {
        // 初始化卡牌位置
        for i in 0..<totalCardsToShow {
            cardOffsets[i] = .zero
            cardOpacities[i] = 0
        }

        // 開始發牌動畫
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            dealingPhase = .dealing

            // 啟動跳動動畫
            startDotAnimation()

            // 依序發出卡牌
            for i in 0..<totalCardsToShow {
                try? await Task.sleep(for: .seconds(dealingDelay))

                let playerIndex = i % playerCount
                let angle = angleForPlayer(index: playerIndex, totalPlayers: playerCount)
                let radians = CGFloat(angle * .pi / 180)
                let radius: CGFloat = 120

                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    cardOpacities[i] = 1
                    cardOffsets[i] = CGSize(
                        width: cos(radians) * radius,
                        height: sin(radians) * radius
                    )
                }

                // 標記玩家收到卡牌
                try? await Task.sleep(for: .milliseconds(200))
                withAnimation {
                    showPlayerCards[playerIndex] = true
                }
            }

            // 完成動畫
            try? await Task.sleep(for: .seconds(0.5))

            withAnimation(.easeOut(duration: 0.3)) {
                for i in 0..<totalCardsToShow {
                    cardOpacities[i] = 0
                }
                showCenterDeck = false
            }

            try? await Task.sleep(for: .milliseconds(300))
            dealingPhase = .complete

            try? await Task.sleep(for: .seconds(0.5))
            onComplete?()
        }
    }

    private func startDotAnimation() {
        dotAnimationTimer?.invalidate()
        dotAnimationTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in
            Task { @MainActor in
                if dealingPhase != .dealing {
                    dotAnimationTimer?.invalidate()
                    dotAnimationTimer = nil
                    return
                }
                dotAnimation += 1
            }
        }
    }
}

// MARK: - DealingPhase

nonisolated private enum DealingPhase {
    case ready
    case dealing
    case complete
}

// MARK: - Preview

#if DEBUG
#Preview("Dealing Animation") {
    DealingAnimationView(
        players: (0..<6).map { i in
            Player.mock(
                id: "player_\(i)",
                displayName: "玩家_\(i + 1)",
                isHost: i == 0
            )
        },
        onComplete: nil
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

#Preview("4 Players") {
    DealingAnimationView(
        players: (0..<4).map { i in
            Player.mock(
                id: "player_\(i)",
                displayName: "忍者_\(i + 1)",
                isHost: i == 0
            )
        },
        onComplete: nil
    )
    .background(Color(hex: "#1A0F2E"))
}
#endif
