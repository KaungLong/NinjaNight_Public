//
//  ShapeshifterOverlay.swift
//  NinjaNight
//
//  百變者互動 Overlay - 全寬面板，替代按鈕區內聯顯示
//

import SwiftUI

struct ShapeshifterOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    let pendingData: [String: String]?
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil

    var body: some View {
        GameInteractionOverlay(
            icon: "🔄",
            title: "百變者",
            step: nil,
            totalSteps: nil,
            description: "查看了兩位玩家的流派牌",
            isMinimized: isMinimized,
            onRequestMinimize: onRequestMinimize
        ) {
            factionComparison
        } buttons: {
            decisionButtons
        }
    }

    // MARK: - Faction Comparison

    private var factionComparison: some View {
        let target1Name = pendingData?["target1Name"] ?? "目標1"
        let target2Name = pendingData?["target2Name"] ?? "目標2"
        let target1DisplayText = pendingData?["target1DisplayText"] ?? "?"
        let target2DisplayText = pendingData?["target2DisplayText"] ?? "?"
        let target1Faction = pendingData?["target1Faction"] ?? "unknown"
        let target2Faction = pendingData?["target2Faction"] ?? "unknown"

        return HStack(spacing: Spacing.lg) {
            VStack(spacing: Spacing.xxs + 2) {
                Text(target1Name)
                    .font(.subheadline.bold())
                    .foregroundColor(Theme.textPrimary)

                factionCardDisplay(faction: target1Faction, displayText: target1DisplayText)
            }

            Image(systemName: "arrow.left.arrow.right")
                .font(.title2)
                .foregroundColor(Theme.textSecondary)

            VStack(spacing: Spacing.xxs + 2) {
                Text(target2Name)
                    .font(.subheadline.bold())
                    .foregroundColor(Theme.textPrimary)

                factionCardDisplay(faction: target2Faction, displayText: target2DisplayText)
            }
        }
        .padding()
        .background(Theme.cardBackground)
        .cornerRadius(Spacing.radiusMedium)
    }

    // MARK: - Decision Buttons

    private var decisionButtons: some View {
        HStack(spacing: Spacing.sm) {
            Button(action: { Task { await viewModel.submitShapeshifterChoice(shouldSwap: false) } }) {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "xmark.circle.fill")
                    Text("不交換")
                }
                .font(.subheadline.bold())
                .foregroundColor(Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.sm)
                .background(Color.gray)
                .cornerRadius(Spacing.radiusMedium)
            }

            Button(action: { Task { await viewModel.submitShapeshifterChoice(shouldSwap: true) } }) {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "arrow.left.arrow.right.circle.fill")
                    Text("交換")
                }
                .font(.subheadline.bold())
                .foregroundColor(Theme.backgroundPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.sm)
                .background(Theme.reflectorColor)
                .cornerRadius(Spacing.radiusMedium)
            }
        }
    }

    // MARK: - Helpers

    private func factionCardDisplay(faction: String, displayText: String) -> some View {
        let resolvedFaction = Faction(rawValue: faction.lowercased())
        let emoji: String
        let bgColor: Color
        switch resolvedFaction {
        case .lotus:
            emoji = GameEmoji.Faction.lotus
            bgColor = Theme.lotusColor
        case .crane:
            emoji = GameEmoji.Faction.crane
            bgColor = Theme.craneColor
        case .ronin:
            emoji = GameEmoji.Faction.ronin
            bgColor = Theme.roninColor
        case nil:
            emoji = GameEmoji.unknown
            bgColor = Theme.textTertiary
        }

        return VStack(spacing: Spacing.xxs) {
            Text(emoji)
                .font(.largeTitle)
            Text(displayText)
                .font(.caption.bold())
                .foregroundColor(Theme.textPrimary)
        }
        .frame(width: 80, height: 100)
        .background(bgColor.opacity(0.8))
        .cornerRadius(Spacing.radiusMedium)
        .overlay(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .stroke(Theme.textTertiary.opacity(0.7), lineWidth: 2)
        )
    }
}
