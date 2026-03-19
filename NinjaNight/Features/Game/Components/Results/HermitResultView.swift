//
//  HermitResultView.swift
//  NinjaNight
//
//  隱士查看流派牌 + 忍者牌專屬動畫
//

import SwiftUI

struct HermitResultView: View {
    let targetName: String
    let factionCard: FactionCard
    let ninjaCard: NinjaCard?
    let onDismiss: () -> Void

    @State private var detailCard: NinjaCard?
    @State private var revealPhase: Int = 0  // 0=初始, 1=流派牌出現, 2=忍者牌出現

    var body: some View {
        VStack(spacing: Spacing.lg) {
            // 標題區
            VStack(spacing: Spacing.xs) {
                ZStack {
                    Circle()
                        .fill(Theme.success.opacity(0.15))
                        .frame(width: 72, height: 72)
                    Image(systemName: "house.fill")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(Theme.success)
                }

                Text("隱士洞察")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.success)

                Text("深入了解 \(targetName) 的秘密")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }

            // 卡牌展示（逐步揭示）
            HStack(spacing: Spacing.lg) {
                // 流派牌
                VStack(spacing: Spacing.xs) {
                    RevealedCardView(
                        factionCard: factionCard,
                        showFlipAnimation: revealPhase >= 1,
                        size: ninjaCard != nil ? .small : .medium
                    )
                    .opacity(revealPhase >= 1 ? 1 : 0)
                    .scaleEffect(revealPhase >= 1 ? 1 : 0.7)
                    .animation(.spring(response: 0.5, dampingFraction: 0.7), value: revealPhase)

                    Text("流派牌")
                        .font(Typography.captionMedium)
                        .foregroundStyle(Theme.textSecondary)
                        .opacity(revealPhase >= 1 ? 1 : 0)
                }

                // 忍者牌（稍晚出現）
                if let ninjaCard {
                    VStack(spacing: Spacing.xs) {
                        RevealedCardView(
                            ninjaCard: ninjaCard,
                            showFlipAnimation: revealPhase >= 2,
                            size: .small
                        )
                        .opacity(revealPhase >= 2 ? 1 : 0)
                        .scaleEffect(revealPhase >= 2 ? 1 : 0.7)
                        .animation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.15), value: revealPhase)
                        .onLongPressGesture(minimumDuration: 0.45) {
                            let impact = UIImpactFeedbackGenerator(style: .light)
                            impact.impactOccurred()
                            detailCard = ninjaCard
                        }

                        Text("忍者牌")
                            .font(Typography.captionMedium)
                            .foregroundStyle(Theme.textSecondary)
                            .opacity(revealPhase >= 2 ? 1 : 0)
                    }
                }
            }
            .onAppear {
                Task {
                    try? await Task.sleep(for: .milliseconds(100))
                    revealPhase = 1
                    try? await Task.sleep(for: .milliseconds(500))
                    revealPhase = 2
                }
            }

            if ninjaCard != nil {
                Text("長按忍者牌查看效果說明")
                    .font(Typography.captionSmall)
                    .foregroundStyle(Theme.textTertiary)
                    .opacity(revealPhase >= 2 ? 1 : 0)
                    .animation(.easeIn(duration: 0.3).delay(0.3), value: revealPhase)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
        .sheet(item: $detailCard) { card in
            NinjaCardInfoSheet(card: card) {
                detailCard = nil
            }
        }
    }
}
