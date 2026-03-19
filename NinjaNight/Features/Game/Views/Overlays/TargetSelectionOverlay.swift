//
//  TargetSelectionOverlay.swift
//  NinjaNight
//
//  目標選擇互動 Overlay - 底部大面板（每列 4 人，依玩家數動態高度）
//

import SwiftUI

struct TargetSelectionOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil

    @State private var showingBlindAssassinKill = false
    @State private var blindKillTargetName: String = ""
    @State private var killIconScale: CGFloat = 0.4
    @State private var shockwaveScale: CGFloat = 0.2
    @State private var shockwaveOpacity: Double = 0

    private let targetsPerRow = 4
    private let targetCellHeight: CGFloat = 74
    private let gridVerticalPadding: CGFloat = 8
    private let maxGridHeight: CGFloat = 280

    private var isBlindAssassin: Bool {
        guard let execution = viewModel.currentExecution else { return false }
        return NinjaCardType(rawValue: execution.cardType) == .blindAssassin
    }

    private var validTargets: [Player] {
        viewModel.validTargetsForCurrentEffect
    }

    private var requiredCount: Int {
        viewModel.currentTargetRequirement == .dual ? 2 : 1
    }

    private var selectedCount: Int {
        viewModel.selectedTargetIds.count
    }

    private var canConfirm: Bool {
        selectedCount >= requiredCount
    }

    private var descriptionText: String {
        if requiredCount == 2 {
            return "請選擇 2 位目標（已選 \(selectedCount)/2）"
        }
        return "請選擇 1 位目標（已選 \(selectedCount)/1）"
    }
    
    private var overlayTitle: String {
        guard let execution = viewModel.currentExecution else {
            return "選擇目標"
        }
        let cardType = NinjaCardType(rawValue: execution.cardType)
        if cardType == .trickster, let effect = TricksterEffect(rawValue: execution.cardNumber) {
            return "選擇目標 · \(effect.displayName)（騙徒 #\(execution.cardNumber)）"
        }
        let cardName = cardType?.displayName ?? execution.cardType
        return "選擇目標 · \(cardName) #\(execution.cardNumber)"
    }

    private var targetColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: targetsPerRow)
    }

    private var targetRows: Int {
        guard !validTargets.isEmpty else { return 1 }
        return Int(ceil(Double(validTargets.count) / Double(targetsPerRow)))
    }

    private var dynamicGridHeight: CGFloat {
        let rows = CGFloat(targetRows)
        let verticalSpacing = CGFloat(max(0, targetRows - 1)) * Spacing.xs
        let contentHeight = rows * targetCellHeight
        return min(maxGridHeight, contentHeight + verticalSpacing + (gridVerticalPadding * 2))
    }

    var body: some View {
        if showingBlindAssassinKill {
            blindAssassinKillAnimation
        } else {
            GameInteractionOverlay(
                icon: "🎯",
                title: overlayTitle,
                step: nil,
                totalSteps: nil,
                description: descriptionText,
                isMinimized: isMinimized,
                onRequestMinimize: onRequestMinimize
            ) {
                targetsGrid
            } buttons: {
                actionButtons
            }
        }
    }

    // MARK: - 盲刺客擊殺確認動畫

    private var blindAssassinKillAnimation: some View {
        CollapsibleOverlayShell(
            backgroundOpacity: 0.7,
            isMinimized: false,
            isMinimizable: false
        ) {
            VStack(spacing: Spacing.lg) {
                ZStack {
                    Circle()
                        .stroke(Theme.accentWarm.opacity(shockwaveOpacity), lineWidth: 3)
                        .frame(width: 80, height: 80)
                        .scaleEffect(shockwaveScale)
                    Circle()
                        .stroke(Theme.accentWarm.opacity(shockwaveOpacity * 0.5), lineWidth: 1.5)
                        .frame(width: 80, height: 80)
                        .scaleEffect(shockwaveScale * 1.4)
                    Circle()
                        .fill(Theme.accentWarm.opacity(0.2))
                        .frame(width: 80, height: 80)
                    Image(systemName: "eye.slash.fill")
                        .font(.system(size: 30, weight: .medium))
                        .foregroundStyle(Theme.accentWarm)
                        .scaleEffect(killIconScale)
                }
                .onAppear {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                        killIconScale = 1.0
                    }
                    withAnimation(.easeOut(duration: 0.7)) {
                        shockwaveScale = 1.6
                        shockwaveOpacity = 0.6
                    }
                    withAnimation(.easeIn(duration: 0.4).delay(0.35)) {
                        shockwaveOpacity = 0
                    }
                }

                VStack(spacing: Spacing.xs) {
                    Text("盲眼刺客")
                        .font(Typography.captionMedium)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.accentWarm.opacity(0.85))
                        .tracking(2)
                    Text("擊殺指令送出")
                        .font(Typography.headlineSmall)
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.accentWarm)
                    Text("\(blindKillTargetName) 已成為目標")
                        .font(Typography.bodyMedium)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(Spacing.xl)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                    .fill(Theme.backgroundPrimary.opacity(0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                            .stroke(Theme.accentWarm.opacity(0.5), lineWidth: 2)
                    )
            )
            .padding(.horizontal, Spacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    private var targetsGrid: some View {
        ScrollView {
            LazyVGrid(columns: targetColumns, spacing: Spacing.xs) {
                ForEach(validTargets, id: \.id) { player in
                    compactTargetButton(player: player)
                }
            }
            .padding(.vertical, gridVerticalPadding)
            .padding(.horizontal, Spacing.xxs)
        }
        .frame(height: dynamicGridHeight)
        .background(Theme.cardBackground.opacity(0.65))
        .cornerRadius(Spacing.radiusMedium)
    }

    private func compactTargetButton(player: Player) -> some View {
        let isSelected = viewModel.selectedTargetIds.contains(player.id)
        return Button {
            viewModel.toggleTarget(player.id)
        } label: {
            VStack(spacing: 4) {
                Circle()
                    .fill(isSelected ? Theme.honorTokenColor : Theme.textTertiary.opacity(0.35))
                    .frame(width: 42, height: 42)
                    .overlay(
                        Text(String(player.displayName.prefix(1)))
                            .font(.caption.bold())
                            .foregroundStyle(isSelected ? Theme.backgroundPrimary : Theme.textPrimary)
                    )
                    .overlay(
                        Circle()
                            .stroke(isSelected ? Theme.honorTokenColor : Color.clear, lineWidth: 2)
                            .scaleEffect(1.12)
                    )

                Text(player.displayName)
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private var actionButtons: some View {
        HStack(spacing: Spacing.sm) {
            Button {
                viewModel.selectedTargetIds.removeAll()
            } label: {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "arrow.counterclockwise")
                    Text("清除")
                }
                .font(.subheadline.bold())
                .foregroundColor(Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.sm)
                .background(Color.gray.opacity(0.5))
                .cornerRadius(Spacing.radiusMedium)
            }

            Button {
                if isBlindAssassin, let targetId = viewModel.selectedTargetIds.first {
                    let targetName = viewModel.validTargetsForCurrentEffect
                        .first { $0.id == targetId }?.displayName ?? "目標"
                    blindKillTargetName = targetName
                    killIconScale = 0.4
                    shockwaveScale = 0.2
                    shockwaveOpacity = 0
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showingBlindAssassinKill = true
                    }
                    Task {
                        try? await Task.sleep(for: .milliseconds(1500))
                        await viewModel.submitTargetSelection()
                    }
                } else {
                    Task { await viewModel.submitTargetSelection() }
                }
            } label: {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: isBlindAssassin ? "eye.slash.fill" : "checkmark.circle.fill")
                    Text(isBlindAssassin ? "擊殺" : "確認目標")
                }
                .font(.subheadline.bold())
                .foregroundColor(Theme.backgroundPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.sm)
                .background(canConfirm ? (isBlindAssassin ? Theme.accentWarm : Theme.honorTokenColor) : Color.gray)
                .cornerRadius(Spacing.radiusMedium)
            }
            .disabled(!canConfirm)
        }
    }
}
