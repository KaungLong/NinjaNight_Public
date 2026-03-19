//
//  FinishedPhaseView.swift
//  NinjaNight
//
//  最終勝利畫面
//

import SwiftUI
#if canImport(ConfettiSwiftUI)
import ConfettiSwiftUI
#endif

// MARK: - FinalVictoryView

struct FinalVictoryView: View {
    @ObservedObject var viewModel: GameViewModel
    let onExit: (() -> Void)?
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var showHeader = false
    @State private var showWinners = false
    @State private var showRanking = false
    @State private var hasPlayedIntro = false
    @State private var confettiTrigger = 0
    @State private var pulseTrophy = false
    
    private var finalWinners: [String] {
        viewModel.finalWinners ?? []
    }
    
    private var winnerPlayers: [Player] {
        viewModel.players
            .filter { finalWinners.contains($0.id) }
            .sorted { lhs, rhs in
                if lhs.honorPoints != rhs.honorPoints {
                    return lhs.honorPoints > rhs.honorPoints
                }
                return lhs.displayName < rhs.displayName
            }
    }
    
    private var rankingPlayers: [Player] {
        viewModel.players.sorted { lhs, rhs in
            if lhs.honorPoints != rhs.honorPoints {
                return lhs.honorPoints > rhs.honorPoints
            }
            return lhs.displayName < rhs.displayName
        }
    }
    
    private var highestScore: Int {
        rankingPlayers.first?.honorPoints ?? 0
    }
    
    private var settledRound: Int {
        max(viewModel.round, 1)
    }
    
    private var hasWinnerData: Bool {
        !winnerPlayers.isEmpty
    }
    
    private var winnerNamesText: String {
        guard hasWinnerData else { return "資料同步中" }
        return winnerPlayers.map(\.displayName).joined(separator: "、")
    }
    
    var body: some View {
        ZStack {
            NNBackground()
            celebrationBackdrop
            
            VStack(spacing: Spacing.md) {
                headerSection
                    .opacity(showHeader ? 1 : 0)
                    .offset(y: showHeader ? 0 : -Spacing.lg)
                
                summarySection
                    .opacity(showHeader ? 1 : 0)
                    .offset(y: showHeader ? 0 : -Spacing.sm)
                
                winnersSection
                    .opacity(showWinners ? 1 : 0)
                    .offset(y: showWinners ? 0 : Spacing.md)
                
                rankingSection
                    .opacity(showRanking ? 1 : 0)
                    .offset(y: showRanking ? 0 : Spacing.md)
                
                Spacer(minLength: Spacing.xxs)
                
                NNButton("返回大廳", style: .secondary, icon: "house.fill") {
                    onExit?()
                }
                .accessibilityLabel("返回大廳")
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.lg)
            .padding(.bottom, Spacing.md)
        }
        .finalVictoryConfetti(trigger: $confettiTrigger)
        .onAppear {
            playIntroIfNeeded()
        }
    }
    
    // MARK: - Sections
    
    private var headerSection: some View {
        VStack(spacing: Spacing.xs) {
            Text(GameEmoji.trophy)
                .font(Typography.displayLarge)
                .scaleEffect(pulseTrophy ? 1.05 : 0.96)
                .shadow(color: Theme.honorTokenColor.opacity(0.45), radius: Spacing.md)
            
            Text("遊戲結束")
                .font(Typography.headlineLarge)
                .fontWeight(.bold)
                .foregroundStyle(Theme.textPrimary)
            
            Text(hasWinnerData ? "最終勝利者：\(winnerNamesText)" : "等待勝利資料同步")
                .font(Typography.bodyMedium)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(hasWinnerData ? "遊戲結束，最終勝利者\(winnerNamesText)" : "遊戲結束，等待勝利資料同步")
    }
    
    private var summarySection: some View {
        HStack(spacing: Spacing.xs) {
            summaryChip(title: "回合", value: "第 \(settledRound) 回")
            summaryChip(title: "最高分", value: "\(highestScore) 分")
            summaryChip(title: "勝者", value: hasWinnerData ? "\(winnerPlayers.count) 人" : "同步中")
        }
        .padding(Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(Theme.cardBackground.opacity(0.95))
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .stroke(Theme.cardBorder, lineWidth: 1)
                )
        )
    }
    
    private func summaryChip(title: String, value: String) -> some View {
        VStack(spacing: Spacing.xxs) {
            Text(title)
                .font(Typography.captionMedium)
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(Typography.labelLarge)
                .foregroundStyle(Theme.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusSmall)
                .fill(Theme.backgroundTertiary.opacity(0.55))
        )
    }
    
    private var winnersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("最終勝利者")
                .font(Typography.titleSmall)
                .foregroundStyle(Theme.honorTokenColor)
            
            if winnerPlayers.isEmpty {
                HStack(spacing: Spacing.xs) {
                    ProgressView()
                        .tint(Theme.accent)
                    Text("同步勝利者資料中...")
                        .font(Typography.bodySmall)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .fill(Theme.cardBackground)
                )
            } else {
                VStack(spacing: Spacing.xs) {
                    ForEach(Array(winnerPlayers.enumerated()), id: \.element.id) { index, player in
                        WinnerResultCard(player: player, rank: index + 1)
                    }
                }
            }
        }
    }
    
    private var rankingSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("終局排名")
                .font(Typography.titleSmall)
                .foregroundStyle(Theme.textPrimary)
            
            VStack(spacing: Spacing.xs) {
                ForEach(Array(rankingPlayers.prefix(6).enumerated()), id: \.element.id) { index, player in
                    HStack(spacing: Spacing.sm) {
                        Text("#\(index + 1)")
                            .font(Typography.labelLarge)
                            .foregroundStyle(finalWinners.contains(player.id) ? Theme.honorTokenColor : Theme.textSecondary)
                            .frame(width: 30, alignment: .leading)
                        
                        Text(player.displayName)
                            .font(Typography.bodyMedium)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        
                        Spacer()
                        
                        Label("\(player.honorPoints)", systemImage: "rosette")
                            .font(Typography.labelMedium)
                            .foregroundStyle(Theme.honorTokenColor)
                    }
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Spacing.xs)
                    .background(
                        RoundedRectangle(cornerRadius: Spacing.radiusSmall)
                            .fill(finalWinners.contains(player.id) ? Theme.honorTokenColor.opacity(0.14) : Theme.backgroundTertiary.opacity(0.42))
                    )
                }
            }
            .padding(Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                    .fill(Theme.cardBackground.opacity(0.94))
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                            .stroke(Theme.cardBorder, lineWidth: 1)
                    )
            )
        }
    }
    
    // MARK: - Backdrop & Motion
    
    private var celebrationBackdrop: some View {
        GeometryReader { geometry in
            ZStack {
                RadialGradient(
                    colors: [Theme.honorTokenColor.opacity(0.24), .clear],
                    center: .top,
                    startRadius: 0,
                    endRadius: geometry.size.width * 0.9
                )
                .offset(y: -geometry.size.height * 0.18)
                
                Circle()
                    .fill(Theme.craneColor.opacity(0.14))
                    .frame(width: geometry.size.width * 0.5)
                    .blur(radius: Spacing.lg)
                    .offset(x: -geometry.size.width * 0.3, y: geometry.size.height * 0.25)
                
                Circle()
                    .fill(Theme.lotusColor.opacity(0.14))
                    .frame(width: geometry.size.width * 0.42)
                    .blur(radius: Spacing.lg)
                    .offset(x: geometry.size.width * 0.28, y: geometry.size.height * 0.18)
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }
    
    private func playIntroIfNeeded() {
        guard !hasPlayedIntro else { return }
        hasPlayedIntro = true

        let trophyPulseDuration = AppConfigStore.shared.finishedTrophyPulseDuration
        let headerRevealSpringResponse = AppConfigStore.shared.finishedHeaderRevealSpringResponse
        let winnersRevealDelay = AppConfigStore.shared.finishedWinnersRevealDelay
        let winnersRevealSpringResponse = AppConfigStore.shared.finishedWinnersRevealSpringResponse
        let rankingRevealDelay = AppConfigStore.shared.finishedRankingRevealDelay
        let rankingRevealDuration = AppConfigStore.shared.finishedRankingRevealDuration
        let rankingRevealDurationReduced = AppConfigStore.shared.finishedRankingRevealDurationReducedMotion
        
        if !reduceMotion {
            withAnimation(.easeInOut(duration: trophyPulseDuration).repeatForever(autoreverses: true)) {
                pulseTrophy = true
            }
        }
        
        Task { @MainActor in
            if !reduceMotion {
                confettiTrigger += 1
            }
            withAnimation(.spring(response: headerRevealSpringResponse, dampingFraction: 0.85)) {
                showHeader = true
            }
            try? await Task.sleep(nanoseconds: secondsToNanoseconds(winnersRevealDelay))
            withAnimation(.spring(response: winnersRevealSpringResponse, dampingFraction: 0.86)) {
                showWinners = true
            }
            try? await Task.sleep(nanoseconds: secondsToNanoseconds(rankingRevealDelay))
            let duration = reduceMotion ? rankingRevealDurationReduced : rankingRevealDuration
            withAnimation(.easeOut(duration: duration)) {
                showRanking = true
            }
        }
    }

    private func secondsToNanoseconds(_ seconds: TimeInterval) -> UInt64 {
        UInt64(max(seconds, 0.01) * 1_000_000_000)
    }
}

// MARK: - Winner Card

private struct WinnerResultCard: View {
    let player: Player
    let rank: Int
    
    private var faction: Faction? {
        player.factionCard?.faction
    }
    
    private var factionColor: Color {
        guard let faction else { return Theme.accent }
        return Theme.color(for: faction)
    }
    
    var body: some View {
        HStack(spacing: Spacing.sm) {
            Text("#\(rank)")
                .font(Typography.labelLarge)
                .foregroundStyle(Theme.honorTokenColor)
                .frame(width: 34)
            
            ZStack {
                Circle()
                    .fill(factionColor.opacity(0.35))
                    .frame(width: 44, height: 44)
                Text(String(player.displayName.prefix(1)).uppercased())
                    .font(Typography.titleSmall)
                    .foregroundStyle(Theme.textPrimary)
            }
            
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(player.displayName)
                    .font(Typography.titleSmall)
                    .foregroundStyle(Theme.textPrimary)
                
                HStack(spacing: Spacing.xxs) {
                    if let faction {
                        Label(faction.displayName, systemImage: "flag.fill")
                            .font(Typography.captionSmall)
                            .foregroundStyle(factionColor)
                    }
                    
                    Label(player.isAlive ? "存活" : "死亡", systemImage: player.isAlive ? "heart.fill" : "xmark.octagon.fill")
                        .font(Typography.captionSmall)
                        .foregroundStyle(player.isAlive ? Theme.success : Theme.error)
                }
            }
            
            Spacer()
            
            HStack(spacing: Spacing.xxs) {
                Image(systemName: "rosette")
                    .foregroundStyle(Theme.honorTokenColor)
                Text("\(player.honorPoints)")
                    .font(Typography.titleSmall)
                    .foregroundStyle(Theme.honorTokenColor)
            }
            
            Image(systemName: "crown.fill")
                .foregroundStyle(Theme.honorTokenColor)
                .font(Typography.titleSmall)
        }
        .padding(Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(Theme.cardBackground.opacity(0.95))
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .stroke(Theme.honorTokenColor.opacity(0.5), lineWidth: 1.2)
                )
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("勝利者第\(rank)名，\(player.displayName)，\(player.honorPoints)分")
    }
}

// MARK: - Confetti Extension

private extension View {
    @ViewBuilder
    func finalVictoryConfetti(trigger: Binding<Int>) -> some View {
        #if canImport(ConfettiSwiftUI)
        self.confettiCannon(
            trigger: trigger,
            num: 48,
            openingAngle: .degrees(38),
            closingAngle: .degrees(142),
            radius: 230
        )
        #else
        self
        #endif
    }
}

// MARK: - Preview

#if DEBUG
struct FinalVictoryView_Previews: PreviewProvider {
    static var previews: some View {
        Text("FinalVictoryView Preview")
    }
}
#endif
