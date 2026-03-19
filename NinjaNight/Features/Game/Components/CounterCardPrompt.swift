//
//  CounterCardPrompt.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/26.
//

import SwiftUI

// MARK: - CounterCardPrompt

/// 反制牌選擇提示
/// 當玩家被攻擊時，顯示是否使用反制牌的選項
struct CounterCardPrompt: View {

    // MARK: - Properties

    let attackerName: String
    let cardType: NinjaCardType  // 攻擊者使用的牌
    let availableCounters: [NinjaCard]  // 可用的反制牌
    let onUseCounter: (NinjaCard) -> Void
    let onDecline: () -> Void
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil
    var isMinimizable: Bool = true


    // MARK: - State

    @State private var selectedCounter: NinjaCard?
    @State private var showAnimation = false

    // MARK: - Body

    var body: some View {
        CollapsibleOverlayShell(
            backgroundOpacity: 0.8,
            isMinimized: isMinimized,
            isMinimizable: isMinimizable,
            onRequestMinimize: onRequestMinimize
        ) {
            // 主要內容
            VStack(spacing: Spacing.lg) {
                // 警告圖示
                warningIcon
                    .scaleEffect(showAnimation ? 1.0 : 0.5)
                    .opacity(showAnimation ? 1 : 0)

                // 攻擊資訊
                attackInfo
                    .opacity(showAnimation ? 1 : 0)
                    .offset(y: showAnimation ? 0 : 20)

                // 反制牌選項
                counterOptions
                    .opacity(showAnimation ? 1 : 0)
                    .offset(y: showAnimation ? 0 : 30)

                // 按鈕區
                buttonArea
                    .opacity(showAnimation ? 1 : 0)


            }
            .padding(Spacing.xl)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Theme.backgroundPrimary)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Theme.error.opacity(0.5), lineWidth: 2)
                    )
            )
            .padding(.horizontal, Spacing.lg)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                showAnimation = true
            }
        }
    }

    // MARK: - Warning Icon

    private var warningIcon: some View {
        ZStack {
            Circle()
                .fill(Theme.error.opacity(0.2))
                .frame(width: 80, height: 80)

            Circle()
                .stroke(Theme.error, lineWidth: 3)
                .frame(width: 80, height: 80)

            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundStyle(Theme.error)
                .symbolEffect(.pulse, options: .repeating)
        }
    }

    // MARK: - Attack Info

    private var attackInfo: some View {
        VStack(spacing: Spacing.sm) {
            Text("你被攻擊了！")
                .font(Typography.headlineMedium)
                .fontWeight(.bold)
                .foregroundStyle(Theme.error)

            HStack(spacing: Spacing.xs) {
                Text(attackerName)
                    .fontWeight(.semibold)
                Text("使用")
                Text(cardType.emoji)
                Text(cardType.displayName)
                    .fontWeight(.semibold)
                Text("攻擊你")
            }
            .font(Typography.bodyMedium)
            .foregroundStyle(Theme.textPrimary)
        }
    }

    // MARK: - Counter Options

    private var counterOptions: some View {
        VStack(spacing: Spacing.md) {
            Text("是否使用反制牌？")
                .font(Typography.bodyLarge)
                .foregroundStyle(Theme.textSecondary)

            HStack(spacing: Spacing.md) {
                ForEach(availableCounters) { card in
                    counterCardOption(card: card)
                }
            }
        }
    }

    private func counterCardOption(card: NinjaCard) -> some View {
        let isSelected = selectedCounter?.id == card.id

        return Button {
            withAnimation(.spring()) {
                selectedCounter = card
            }
        } label: {
            VStack(spacing: Spacing.xs) {
                // 卡片
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(card.type.themeColor.opacity(isSelected ? 0.4 : 0.2))
                        .frame(width: 80, height: 110)

                    RoundedRectangle(cornerRadius: 12)
                        .stroke(
                            isSelected ? Theme.accent : card.type.themeColor,
                            lineWidth: isSelected ? 3 : 1
                        )
                        .frame(width: 80, height: 110)

                    VStack(spacing: Spacing.xxs) {
                        Text(card.type.emoji)
                            .font(.system(size: 32))

                        Text(card.type.displayName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                    }

                    // 選中標記
                    if isSelected {
                        VStack {
                            HStack {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundStyle(Theme.accent)
                            }
                            Spacer()
                        }
                        .padding(Spacing.xxs + 2)
                    }
                }

                // 效果說明
                Text(card.type == .martyr ? "死亡但獲得標記" : "存活並反殺")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.textTertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Button Area

    private var buttonArea: some View {
        VStack(spacing: Spacing.sm) {
            // 使用反制牌
            if let counter = selectedCounter {
                Button {
                    onUseCounter(counter)
                } label: {
                    HStack(spacing: Spacing.sm) {
                        Image(systemName: "shield.fill")
                        Text("使用 \(counter.type.displayName)")
                    }
                    .font(Typography.bodyLarge)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.md)
                    .background(
                        LinearGradient(
                            colors: [counter.type.themeColor, counter.type.themeColor.opacity(0.7)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            // 不使用
            Button {
                onDecline()
            } label: {
                Text("不使用反制牌")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.sm)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.textTertiary.opacity(0.5), lineWidth: 1)
                    )
            }
        }
    }


}

// MARK: - Preview

#if DEBUG
#Preview("Counter Prompt - Both Cards") {
    CounterCardPrompt(
        attackerName: "玩家A",
        cardType: .blindAssassin,
        availableCounters: [
            NinjaCard(type: .martyr, number: 0),
            NinjaCard(type: .reflector, number: 0)
        ],
        onUseCounter: { _ in },
        onDecline: { }
    )
}

#Preview("Counter Prompt - Martyr Only") {
    CounterCardPrompt(
        attackerName: "玩家B",
        cardType: .jonin,
        availableCounters: [
            NinjaCard(type: .martyr, number: 0)
        ],
        onUseCounter: { _ in },
        onDecline: { }
    )
}
#endif
