//
//  BlindAssassinResultView.swift
//  NinjaNight
//
//  盲眼刺客擊殺專屬動畫
//

import SwiftUI

// MARK: - BlindAssassinKillResultView

struct BlindAssassinKillResultView: View {
    let targetName: String
    let onDismiss: () -> Void

    @State private var showBlade = false
    @State private var bladeScale: CGFloat = 0.3
    @State private var shockwaveScale: CGFloat = 0.2
    @State private var shockwaveOpacity: Double = 0

    var body: some View {
        VStack(spacing: Spacing.lg) {
            // 動畫圖標區
            ZStack {
                // 衝擊波圓環
                Circle()
                    .stroke(Theme.accentWarm.opacity(shockwaveOpacity), lineWidth: 3)
                    .frame(width: 80, height: 80)
                    .scaleEffect(shockwaveScale)

                Circle()
                    .stroke(Theme.accentWarm.opacity(shockwaveOpacity * 0.5), lineWidth: 1.5)
                    .frame(width: 80, height: 80)
                    .scaleEffect(shockwaveScale * 1.4)

                // 主圓背景
                Circle()
                    .fill(Theme.accentWarm.opacity(0.2))
                    .frame(width: 80, height: 80)

                // 刀刃符號
                Image(systemName: "eye.slash.fill")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(Theme.accentWarm)
                    .scaleEffect(bladeScale)
            }
            .onAppear {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                    bladeScale = 1.0
                }
                withAnimation(.easeOut(duration: 0.8)) {
                    shockwaveScale = 1.6
                    shockwaveOpacity = 0.6
                }
                withAnimation(.easeIn(duration: 0.4).delay(0.4)) {
                    shockwaveOpacity = 0
                }
            }

            VStack(spacing: Spacing.xs) {
                Text("盲眼刺客")
                    .font(Typography.captionMedium)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.accentWarm.opacity(0.8))
                    .tracking(2)

                Text("擊殺成功")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.accentWarm)

                Text("\(targetName) 已被盲眼刺客擊殺")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}

// MARK: - JoninKillResultView

struct JoninKillResultView: View {
    let targetName: String
    let onDismiss: () -> Void

    @State private var crownScale: CGFloat = 0.5
    @State private var crownOpacity: Double = 0

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.error.opacity(0.18))
                    .frame(width: 80, height: 80)

                Image(systemName: "crown.fill")
                    .font(.system(size: 36, weight: .medium))
                    .foregroundStyle(Theme.error)
                    .scaleEffect(crownScale)
                    .opacity(crownOpacity)
            }
            .onAppear {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) {
                    crownScale = 1.0
                    crownOpacity = 1
                }
            }

            VStack(spacing: Spacing.xs) {
                Text("上忍決策")
                    .font(Typography.captionMedium)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.error.opacity(0.8))
                    .tracking(2)

                Text("下令擊殺")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.error)

                Text("上忍下令擊殺 \(targetName)")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}

// MARK: - JoninSpareResultView

struct JoninSpareResultView: View {
    let targetName: String
    let onDismiss: () -> Void

    @State private var shimmer: CGFloat = -1

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .fill(Theme.honorTokenColor.opacity(0.15))
                    .frame(width: 80, height: 80)

                Image(systemName: "crown.fill")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(Theme.honorTokenColor)
                    .symbolEffect(.bounce.up.byLayer, options: .nonRepeating)
            }

            VStack(spacing: Spacing.xs) {
                Text("上忍決策")
                    .font(Typography.captionMedium)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.honorTokenColor.opacity(0.8))
                    .tracking(2)

                Text("網開一面")
                    .font(Typography.headlineSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.honorTokenColor)

                Text("上忍選擇放過 \(targetName)")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
    }
}
