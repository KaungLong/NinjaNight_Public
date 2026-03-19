//
//  MastermindResultView.swift
//  NinjaNight
//
//  首腦勝利結果
//

import SwiftUI

struct MastermindResultView: View {
    let playerName: String
    let faction: Faction
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.mastermindColor.opacity(0.3))
                    .frame(width: 100, height: 100)

                Text("🧠")
                    .font(.system(size: 60))
            }

            VStack(spacing: Spacing.sm) {
                Text("首腦揭曉！")
                    .font(Typography.headlineLarge)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.mastermindColor)

                HStack(spacing: Spacing.xs) {
                    Text(playerName)
                        .fontWeight(.bold)
                    Text("持有首腦牌並存活")
                }
                .font(Typography.bodyLarge)
                .foregroundStyle(Theme.textPrimary)

                HStack(spacing: Spacing.sm) {
                    Text(faction.emoji)
                        .font(.system(size: 28))
                    Text("\(faction.displayName) 直接獲勝！")
                        .font(Typography.headlineSmall)
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.color(for: faction))
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Theme.color(for: faction).opacity(0.2))
                )
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}
