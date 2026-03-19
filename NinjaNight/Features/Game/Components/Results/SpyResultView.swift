//
//  SpyResultView.swift
//  NinjaNight
//
//  密探查看流派牌專屬動畫
//

import SwiftUI

struct SpyResultView: View {
    let targetName: String
    let factionCard: FactionCard
    let onDismiss: () -> Void

    @State private var scanLineOffset: CGFloat = -60
    @State private var showCard = false

    var body: some View {
        VStack(spacing: Spacing.lg) {
            // 標題區
            VStack(spacing: Spacing.xs) {
                ZStack {
                    Circle()
                        .fill(Theme.craneColor.opacity(0.15))
                        .frame(width: 72, height: 72)
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 36, weight: .light))
                        .foregroundStyle(Theme.craneColor)
                        .symbolEffect(.pulse, options: .repeating)
                }

                Text("密探偵查")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.craneColor)

                Text("查看了 \(targetName) 的身份")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }

            // 流派牌（帶掃描線動畫）
            ZStack {
                VStack(spacing: Spacing.xs) {
                    RevealedCardView(
                        factionCard: factionCard,
                        showFlipAnimation: true,
                        size: .medium
                    )
                    Text("流派牌")
                        .font(Typography.captionMedium)
                        .foregroundStyle(Theme.textSecondary)
                }

                // 掃描線效果
                if showCard {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.clear,
                                    Theme.craneColor.opacity(0.35),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: 12)
                        .offset(y: scanLineOffset)
                        .clipped()
                }
            }
            .frame(height: 130)
            .clipped()
            .onAppear {
                showCard = true
                withAnimation(.linear(duration: 1.2).repeatCount(2, autoreverses: false)) {
                    scanLineOffset = 60
                }
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}
