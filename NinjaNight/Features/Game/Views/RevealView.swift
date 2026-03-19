//
//  RevealView.swift
//  NinjaNight
//
//  揭示階段畫面
//  顯示本回合結果、全員流派揭示與確認操作
//

import SwiftUI
#if canImport(ConfettiSwiftUI)
import ConfettiSwiftUI
#endif

// MARK: - RevealView

struct RevealView: View {
    @ObservedObject var viewModel: GameViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var confettiTrigger = 0
    @State private var isMastermindSpotlightActive = false
    @State private var lastCelebratedMastermindKey: String?

    private enum RevealPresentationState {
        case readyToConfirm
        case confirmedWaiting
        case allConfirmed
    }

    private var hasConfirmed: Bool {
        guard let myId = viewModel.currentPlayer?.id else { return false }
        return viewModel.progress.completed.contains(myId)
    }

    private var revealPresentationState: RevealPresentationState {
        if viewModel.progress.isAllCompleted { return .allConfirmed }
        return hasConfirmed ? .confirmedWaiting : .readyToConfirm
    }

    private var winner: RoundWinner {
        viewModel.roundResult?.winner ?? .tie
    }
    
    private var isRoundResultReady: Bool {
        viewModel.roundResult != nil
    }

    private var winnerThemeColor: Color {
        switch winner {
        case .lotus: return Theme.lotusColor
        case .crane: return Theme.craneColor
        case .tie: return Theme.warning
        case .roninMastermind: return Theme.roninColor
        }
    }

    private var winnerTitle: String {
        guard let result = viewModel.roundResult else {
            return winner.displayText
        }
        return result.winnerDisplayTextWithMastermind
    }

    private var hasAliveRonin: Bool {
        viewModel.players.contains { $0.isAlive && $0.factionCard?.faction == .ronin }
    }

    private var mastermindHolderId: String? {
        viewModel.roundResult?.mastermindHolder
    }

    private var mastermindHolderName: String? {
        guard let holderId = mastermindHolderId else { return nil }
        return viewModel.players.first { $0.id == holderId }?.displayName
    }

    private var myTokenAward: HonorToken? {
        guard let myId = viewModel.currentPlayer?.id else { return nil }
        return viewModel.drawnTokens[myId]
    }

    var body: some View {
        ZStack {
            NNBackground()

            GeometryReader { geometry in
                let columns = playerGridColumns(for: geometry.size.width)
                VStack(spacing: Spacing.xs) {
                    headerSection
                    roundSummarySection
                    playerGridSection(columns: columns)
                        .frame(maxHeight: .infinity, alignment: .top)
                    footerSection
                }
                .padding(.horizontal, Spacing.sm)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.xs)
            }
        }
        .revealConfetti(trigger: $confettiTrigger)
        .onAppear {
            triggerMastermindCelebrationIfNeeded()
        }
        .onChange(of: viewModel.roundResult) { _, _ in
            triggerMastermindCelebrationIfNeeded()
        }
        .onChange(of: viewModel.round) { _, _ in
            lastCelebratedMastermindKey = nil
            isMastermindSpotlightActive = false
        }
        .onDisappear {
            // 清理一次性特效旗標，避免下一次進入殘留
            isMastermindSpotlightActive = false
            lastCelebratedMastermindKey = nil
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        HStack(spacing: Spacing.xs) {
            Text("揭示總覽")
                .font(Typography.titleMedium)
                .foregroundStyle(Theme.textPrimary)

            Text("第 \(viewModel.round) 回合")
                .font(Typography.captionLarge)
                .foregroundStyle(Theme.textSecondary)

            Spacer(minLength: 0)

            Text("\(viewModel.progress.completed.count)/\(viewModel.progress.required.count)")
                .font(Typography.captionLarge)
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, Spacing.xs)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.backgroundTertiary))
        }
    }

    private var roundSummarySection: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            HStack(spacing: Spacing.xs) {
                if isRoundResultReady {
                    Text(winner.emoji)
                        .font(Typography.titleMedium)
                    
                    Text("勝方：\(winnerTitle)")
                        .font(Typography.titleSmall)
                        .foregroundStyle(Theme.textPrimary)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                } else {
                    ProgressView()
                        .tint(Theme.accent)
                    Text("揭示資料同步中...")
                        .font(Typography.bodySmall)
                        .foregroundStyle(Theme.textSecondary)
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: Spacing.xxs) {
                if let holderName = mastermindHolderName {
                    compactSummaryTag(
                        title: "首腦 \(holderName)",
                        systemImage: "brain.head.profile",
                        foreground: Theme.mastermindColor,
                        background: Theme.mastermindColor.opacity(0.16)
                    )
                }

                if hasAliveRonin && winner != .roninMastermind {
                    compactSummaryTag(
                        title: "浪人存活",
                        systemImage: "person.fill.questionmark",
                        foreground: Theme.warning,
                        background: Theme.warning.opacity(0.16)
                    )
                }

                if let myTokenAward {
                    compactSummaryTag(
                        title: "+\(myTokenAward.value.rawValue) 榮譽",
                        systemImage: "rosette",
                        foreground: Theme.honorTokenColor,
                        background: Theme.honorTokenColor.opacity(0.18)
                    )
                }

                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusSmall)
                .fill(Theme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusSmall)
                        .stroke(winnerThemeColor.opacity(0.45), lineWidth: 1.2)
                )
        )
    }

    private func playerGridSection(columns: [GridItem]) -> some View {
        LazyVGrid(columns: columns, spacing: Spacing.xs) {
            ForEach(viewModel.players, id: \.id) { player in
                PlayerRevealCard(
                    player: player,
                    publicData: viewModel.publicPlayers[player.id],
                    isCurrentPlayer: player.id == viewModel.currentPlayer?.id,
                    willReceiveToken: viewModel.expectedTokenRecipientIds.contains(player.id),
                    receivedToken: viewModel.drawnTokens[player.id],
                    isMastermindHolder: viewModel.roundResult?.mastermindHolder == player.id,
                    spotlightMastermind: isMastermindSpotlightActive
                )
            }
        }
    }

    private var footerSection: some View {
        VStack(spacing: Spacing.xs) {
            statusHint

            NNButton(
                confirmButtonTitle,
                style: hasConfirmed ? .ghost : .primary,
                icon: hasConfirmed ? "checkmark.circle.fill" : "checkmark.circle",
                isDisabled: hasConfirmed || !isRoundResultReady
            ) {
                viewModel.confirmReveal()
            }
        }
    }

    private var statusHint: some View {
        HStack(spacing: Spacing.xs) {
            if !isRoundResultReady {
                ProgressView()
                    .tint(Theme.accent)
                Text("等待揭示資料完成同步")
                    .foregroundStyle(Theme.textSecondary)
            } else if revealPresentationState == .readyToConfirm {
                Image(systemName: "hand.tap.fill")
                    .foregroundStyle(Theme.accent)
                Text("請確認揭示結果，進入結算")
                    .foregroundStyle(Theme.textSecondary)
            } else if revealPresentationState == .confirmedWaiting {
                ProgressView()
                    .tint(Theme.accent)
                Text("已確認，等待其他玩家 \(viewModel.progress.completed.count)/\(viewModel.progress.required.count)")
                    .foregroundStyle(Theme.textSecondary)
            } else {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(Theme.success)
                Text("全體玩家已確認，即將進入結算")
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .font(Typography.captionLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lineLimit(1)
    }

    private func compactSummaryTag(
        title: String,
        systemImage: String,
        foreground: Color,
        background: Color
    ) -> some View {
        Label(title, systemImage: systemImage)
            .font(Typography.captionSmall)
            .foregroundStyle(foreground)
            .lineLimit(1)
            .padding(.horizontal, Spacing.xxs)
            .padding(.vertical, 3)
            .background(Capsule().fill(background))
    }

    private func playerGridColumns(for width: CGFloat) -> [GridItem] {
        let count = gridColumnCount(for: width, playerCount: viewModel.players.count)
        return Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: count)
    }

    private func gridColumnCount(for width: CGFloat, playerCount: Int) -> Int {
        if playerCount >= 11 { return 6 }
        if playerCount >= 9 { return 5 }
        if playerCount >= 7 { return 4 }
        if playerCount >= 5 { return 3 }
        if width < 360 { return 2 }
        return 3
    }

    private var confirmButtonTitle: String {
        guard isRoundResultReady else {
            return "揭示資料同步中"
        }
        
        switch revealPresentationState {
        case .readyToConfirm:
            return "確認揭示結果"
        case .confirmedWaiting:
            return "已確認，等待其他玩家"
        case .allConfirmed:
            return "全部玩家已確認"
        }
    }

    // MARK: - Effects

    private func triggerMastermindCelebrationIfNeeded() {
        guard let result = viewModel.roundResult,
              result.isMastermindVictory,
              let holderId = result.mastermindHolder else {
            return
        }

        let celebrationKey = "\(viewModel.round)-\(holderId)"
        guard lastCelebratedMastermindKey != celebrationKey else { return }
        lastCelebratedMastermindKey = celebrationKey

        if !reduceMotion {
            let pulseDuration = AppConfigStore.shared.revealMastermindSpotlightPulseDuration
            let pulseRepeatCount = AppConfigStore.shared.revealMastermindSpotlightPulseRepeatCount
            let holdDuration = AppConfigStore.shared.revealMastermindSpotlightHoldDuration
            let fadeOutDuration = AppConfigStore.shared.revealMastermindSpotlightFadeOutDuration

            confettiTrigger += 1
            withAnimation(.easeInOut(duration: pulseDuration).repeatCount(pulseRepeatCount, autoreverses: true)) {
                isMastermindSpotlightActive = true
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(holdDuration))
                withAnimation(.easeOut(duration: fadeOutDuration)) {
                    isMastermindSpotlightActive = false
                }
            }
        } else {
            isMastermindSpotlightActive = true
        }
    }
}

// MARK: - PlayerRevealCard

private struct PlayerRevealCard: View {
    let player: Player
    let publicData: PublicPlayerData?
    let isCurrentPlayer: Bool
    let willReceiveToken: Bool
    let receivedToken: HonorToken?
    let isMastermindHolder: Bool
    let spotlightMastermind: Bool

    private var revealedFactionCard: FactionCard? {
        guard let publicData,
              let raw = publicData.revealedFaction,
              let faction = Faction(rawValue: raw) else {
            return nil
        }
        let number = publicData.revealedFactionNumber ?? 0
        return FactionCard(faction: faction, number: number)
    }

    private var statusText: String {
        player.isAlive ? "存活" : "死亡"
    }

    private var statusColor: Color {
        player.isAlive ? Theme.success : Theme.error
    }

    private var cardBorderColor: Color {
        if let faction = revealedFactionCard?.faction {
            return Theme.color(for: faction).opacity(0.45)
        }
        return Theme.cardBorder
    }

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            HStack(spacing: 4) {
                Text(player.displayName)
                    .font(Typography.captionLarge)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                if isCurrentPlayer {
                    Text("你")
                        .font(Typography.captionSmall)
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.craneColor.opacity(0.24)))
                }
                Spacer(minLength: 0)

                if isMastermindHolder {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.mastermindColor)
                }
            }

            factionStrip

            HStack(spacing: 4) {
                miniPill(
                    title: statusText,
                    systemImage: player.isAlive ? "heart.fill" : "xmark.octagon.fill",
                    foreground: statusColor,
                    background: statusColor.opacity(0.18)
                )
                tokenPill
                Spacer(minLength: 0)
            }.frame(minHeight: 16)
        }
        .padding(6)
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(Theme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .stroke(cardBorderColor, lineWidth: spotlightLineWidth)
                )
        )
        .shadow(
            color: spotlightColor.opacity(spotlightOpacity),
            radius: spotlightRadius
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var factionStrip: some View {
        Group {
            if let factionCard = revealedFactionCard {
                let factionColor = Theme.color(for: factionCard.faction)
                HStack(spacing: 4) {
                    Text(factionCard.faction.emoji)
                        .font(.system(size: 12))
                    Text(shortName(for: factionCard.faction))
                        .font(.system(size: 10, weight: .bold))
                        .lineLimit(1)
                    if factionCard.number > 0 {
                        Text("#\(factionCard.number)")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.CardVisual.Faction.symbol)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Theme.CardVisual.Faction.baseDark,
                                    factionColor.opacity(0.7)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(factionColor.opacity(0.8), lineWidth: 1)
                )
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "eye.slash.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("未揭示")
                        .font(.system(size: 10, weight: .semibold))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.textTertiary)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Theme.backgroundTertiary)
                )
            }
        }
    }

    @ViewBuilder
    private var tokenPill: some View {
        if receivedToken != nil || willReceiveToken {
            miniEmojiPill(
                title: "+1",
                emoji: GameEmoji.honorToken,
                foreground: Theme.honorTokenColor,
                background: Theme.honorTokenColor.opacity(0.2)
            )
        } else {
            EmptyView()
        }
    }

    private var spotlightLineWidth: CGFloat {
        (isMastermindHolder && spotlightMastermind) ? 2.2 : 1
    }

    private var spotlightColor: Color {
        isMastermindHolder ? Theme.mastermindColor : .clear
    }

    private var spotlightOpacity: Double {
        (isMastermindHolder && spotlightMastermind) ? 0.55 : 0
    }

    private var spotlightRadius: CGFloat {
        (isMastermindHolder && spotlightMastermind) ? 12 : 0
    }

    private var accessibilitySummary: String {
        var parts: [String] = [player.displayName]
        if let faction = revealedFactionCard?.faction {
            parts.append(faction.displayName)
        }
        if let number = revealedFactionCard?.number, number > 0 {
            parts.append("編號 \(number)")
        }
        parts.append(statusText)
        if isMastermindHolder {
            parts.append("持有首腦")
        }
        if receivedToken != nil || willReceiveToken {
            parts.append("榮譽標記 +1")
        }
        return parts.joined(separator: "，")
    }

    private func miniPill(
        title: String,
        systemImage: String,
        foreground: Color,
        background: Color
    ) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(foreground)
            .lineLimit(1)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Capsule().fill(background))
    }

    private func miniEmojiPill(
        title: String,
        emoji: String,
        foreground: Color,
        background: Color
    ) -> some View {
        HStack(spacing: 3) {
            Text(emoji)
            Text(title)
        }
        .font(.system(size: 9, weight: .semibold))
        .foregroundStyle(foreground)
        .lineLimit(1)
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .background(Capsule().fill(background))
    }

    private func shortName(for faction: Faction) -> String {
        switch faction {
        case .lotus: return "蓮花"
        case .crane: return "仙鶴"
        case .ronin: return "浪人"
        }
    }
}

// MARK: - Confetti Extension

private extension View {
    @ViewBuilder
    func revealConfetti(trigger: Binding<Int>) -> some View {
        #if canImport(ConfettiSwiftUI)
        self.confettiCannon(trigger: trigger)
        #else
        self
        #endif
    }
}

// MARK: - Preview

#if DEBUG
struct RevealView_Previews: PreviewProvider {
    static var previews: some View {
        Text("RevealView Preview")
    }
}
#endif
