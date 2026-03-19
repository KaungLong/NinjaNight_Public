//
//  KillResultView.swift
//  NinjaNight
//
//  擊殺成功 + 被反制結果
//

import SwiftUI

struct KillSuccessResultView: View {
    let targetName: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.error.opacity(0.2))
                    .frame(width: 80, height: 80)

                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(Theme.error)
                    .symbolEffect(.pulse.wholeSymbol, options: .repeating)
            }

            VStack(spacing: Spacing.xs) {
                Text("擊殺成功")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.error)

                Text("\(targetName) 已被擊殺")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}

struct KillCounteredResultView: View {
    let targetName: String
    let counterPlayerName: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.mastermindColor.opacity(0.2))
                    .frame(width: 80, height: 80)

                Image(systemName: "shield.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(Theme.mastermindColor)
                    .symbolEffect(.bounce, options: .repeating)
            }

            VStack(spacing: Spacing.xs) {
                Text("攻擊被反制！")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.mastermindColor)

                Text("\(counterPlayerName) 反制了你對 \(targetName) 的攻擊")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}
