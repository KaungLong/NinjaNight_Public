//
//  JoninIntelResultView.swift
//  NinjaNight
//
//  上忍偵查結果
//

import SwiftUI

struct JoninIntelResultView: View {
    let targetId: String
    let targetName: String
    let factionCard: FactionCard
    let showCards: Bool
    let onJoninKillConfirm: ((Bool, String) -> Void)?
    let dismissWithAnimation: () -> Void

    private enum DecisionPhase {
        case deciding
        case killed
        case spared
    }

    @State private var decisionPhase: DecisionPhase = .deciding
    @State private var confirmIconScale: CGFloat = 0.5
    @State private var confirmIconOpacity: Double = 0

    var body: some View {
        switch decisionPhase {
        case .deciding:
            decidingContent
        case .killed:
            killedConfirmContent
        case .spared:
            sparedConfirmContent
        }
    }

    // MARK: - 決策畫面

    private var decidingContent: some View {
        VStack(spacing: Spacing.lg) {
            // 上忍標題 + 流派牌
            VStack(spacing: Spacing.xs) {
                ZStack {
                    Circle()
                        .fill(Theme.honorTokenColor.opacity(0.15))
                        .frame(width: 72, height: 72)
                    Image(systemName: "crown.fill")
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(Theme.honorTokenColor)
                }
                Text("上忍偵查")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.honorTokenColor)
                Text("\(targetName) 的身份")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }

            VStack(spacing: Spacing.xs) {
                RevealedCardView(
                    factionCard: factionCard,
                    showFlipAnimation: showCards,
                    size: .medium
                )
                Text("流派牌")
                    .font(Typography.captionMedium)
                    .foregroundStyle(Theme.textSecondary)
            }

            VStack(spacing: Spacing.sm) {
                Text("是否擊殺 \(targetName)？")
                    .font(Typography.bodyLarge)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.textPrimary)

                HStack(spacing: Spacing.md) {
                    Button {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                            decisionPhase = .spared
                        }
                        Task {
                            try? await Task.sleep(for: .milliseconds(1400))
                            onJoninKillConfirm?(false, targetId)
                            dismissWithAnimation()
                        }
                    } label: {
                        Text("放過")
                            .font(Typography.bodyMedium)
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Spacing.sm)
                            .background(
                                RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                                    .fill(Color.gray.opacity(0.5))
                            )
                    }

                    Button {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                            decisionPhase = .killed
                        }
                        Task {
                            try? await Task.sleep(for: .milliseconds(1400))
                            onJoninKillConfirm?(true, targetId)
                            dismissWithAnimation()
                        }
                    } label: {
                        HStack(spacing: Spacing.xs) {
                            Image(systemName: "figure.fencing")
                            Text("擊殺")
                        }
                        .font(Typography.bodyMedium)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.sm)
                        .background(
                            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                                .fill(Theme.error)
                        )
                    }
                }
            }
            .padding(.top, Spacing.sm)
        }
    }

    // MARK: - 擊殺確認動畫

    private var killedConfirmContent: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.error.opacity(0.18))
                    .frame(width: 80, height: 80)
                    .scaleEffect(confirmIconScale)

                Image(systemName: "crown.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(Theme.error)
                    .scaleEffect(confirmIconScale)
                    .opacity(confirmIconOpacity)
            }
            .onAppear {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.5)) {
                    confirmIconScale = 1.0
                    confirmIconOpacity = 1
                }
            }

            VStack(spacing: Spacing.xs) {
                Text("上忍決策")
                    .font(Typography.captionMedium)
                    .foregroundStyle(Theme.error.opacity(0.8))
                    .tracking(2)
                Text("下令擊殺")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.error)
                Text("上忍下令擊殺 \(targetName)")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .onAppear {
            confirmIconScale = 0.5
            confirmIconOpacity = 0
        }
    }

    // MARK: - 放過確認動畫

    private var sparedConfirmContent: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.honorTokenColor.opacity(0.15))
                    .frame(width: 80, height: 80)
                    .scaleEffect(confirmIconScale)

                Image(systemName: "crown.fill")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(Theme.honorTokenColor)
                    .scaleEffect(confirmIconScale)
                    .opacity(confirmIconOpacity)
                    .symbolEffect(.bounce.up.byLayer, options: .nonRepeating)
            }
            .onAppear {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) {
                    confirmIconScale = 1.0
                    confirmIconOpacity = 1
                }
            }

            VStack(spacing: Spacing.xs) {
                Text("上忍決策")
                    .font(Typography.captionMedium)
                    .foregroundStyle(Theme.honorTokenColor.opacity(0.8))
                    .tracking(2)
                Text("網開一面")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.honorTokenColor)
                Text("上忍選擇放過 \(targetName)")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .onAppear {
            confirmIconScale = 0.5
            confirmIconOpacity = 0
        }
    }
}
