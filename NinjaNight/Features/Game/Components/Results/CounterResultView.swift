//
//  CounterResultView.swift
//  NinjaNight
//
//  殉道者 + 還施僧反制結果
//

import SwiftUI

struct MartyrCounterResultView: View {
    let targetName: String
    let attackerName: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.martyrColor.opacity(0.2))
                    .frame(width: 80, height: 80)

                Text("🙏")
                    .font(.system(size: 50))
            }

            VStack(spacing: Spacing.xs) {
                Text("殉道者！")
                    .font(Typography.headlineMedium)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.martyrColor)

                Text("\(targetName) 使用殉道者")
                    .font(Typography.bodyLarge)
                    .foregroundStyle(Theme.textPrimary)

                Text("雖然死亡，但獲得一枚榮譽標記")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: Spacing.sm) {
                Text(GameEmoji.honorToken)
                    .font(.system(size: 32))
                Text("+1 榮譽標記")
                    .font(Typography.bodyLarge)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.honorTokenColor)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Theme.honorTokenColor.opacity(0.1))
            )

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}

struct ReflectorCounterResultView: View {
    let targetName: String
    let attackerName: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.reflectorColor.opacity(0.2))
                    .frame(width: 80, height: 80)

                Text("🪞")
                    .font(.system(size: 50))
            }

            VStack(spacing: Spacing.xs) {
                Text("還施僧！")
                    .font(Typography.headlineMedium)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.reflectorColor)

                Text("\(targetName) 使用還施僧")
                    .font(Typography.bodyLarge)
                    .foregroundStyle(Theme.textPrimary)

                Text("成功存活並反殺 \(attackerName)！")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.error)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: Spacing.sm) {
                Text(GameEmoji.skull)
                    .font(.system(size: 32))
                Text("\(attackerName) 被反殺")
                    .font(Typography.bodyLarge)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.error)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.red.opacity(0.1))
            )

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}
