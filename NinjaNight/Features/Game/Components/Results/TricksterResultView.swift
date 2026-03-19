//
//  TricksterResultView.swift
//  NinjaNight
//
//  騙徒效果結果
//

import SwiftUI

struct TricksterResultView: View {
    let effect: TricksterEffect
    let description: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.tricksterColor.opacity(0.2))
                    .frame(width: 80, height: 80)

                Image(systemName: "theatermasks.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(Theme.tricksterColor)
            }

            VStack(spacing: Spacing.xs) {
                Text("\(effect.displayName)")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.tricksterColor)

                Text(description)
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}
