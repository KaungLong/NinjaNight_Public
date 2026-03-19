//
//  StatusResultView.swift
//  NinjaNight
//
//  等待/已行動/無需行動狀態結果
//

import SwiftUI

struct WaitingResultView: View {
    var body: some View {
        VStack(spacing: Spacing.lg) {
            ProgressView()
                .scaleEffect(2)
                .tint(Theme.accent)
                .frame(height: 60)

            VStack(spacing: Spacing.xs) {
                Text("等待其他玩家")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.textPrimary)

                Text("請稍候，其他玩家正在行動...")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

struct AlreadyActedResultView: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.success.opacity(0.2))
                    .frame(width: 80, height: 80)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(Theme.success)
            }

            VStack(spacing: Spacing.xs) {
                Text("行動完成")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.success)

                Text("等待其他玩家完成行動")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}

struct NoActionNeededResultView: View {
    let subPhase: ActionSubPhase
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: 80, height: 80)

                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(Color.gray)
            }

            VStack(spacing: Spacing.xs) {
                Text("無需行動")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.textPrimary)

                Text("你沒有 \(subPhase.cardType.displayName) 牌\n本階段自動跳過")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}

struct RevealConfirmationResultView: View {
    let title: String
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.info.opacity(0.2))
                    .frame(width: 80, height: 80)

                Image(systemName: "eye.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(Theme.info)
            }

            VStack(spacing: Spacing.xs) {
                Text("情報揭示")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.textPrimary)

                Text(title)
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)

                Text(message)
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}
