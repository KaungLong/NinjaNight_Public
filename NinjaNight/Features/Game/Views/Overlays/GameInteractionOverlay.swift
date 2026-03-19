//
//  GameInteractionOverlay.swift
//  NinjaNight
//
//  通用決策面板容器 - 從底部滑出的半透明 Overlay
//

import SwiftUI

struct GameInteractionOverlay<Content: View, Buttons: View>: View {
    let icon: String
    let title: String
    let step: Int?
    let totalSteps: Int?
    let description: String
    let isMinimized: Bool
    let onRequestMinimize: (() -> Void)?
    let isMinimizable: Bool
    @ViewBuilder let content: () -> Content
    @ViewBuilder let buttons: () -> Buttons

    @State private var showContent = false

    init(
        icon: String,
        title: String,
        step: Int?,
        totalSteps: Int?,
        description: String,
        isMinimized: Bool = false,
        onRequestMinimize: (() -> Void)? = nil,
        isMinimizable: Bool = true,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder buttons: @escaping () -> Buttons
    ) {
        self.icon = icon
        self.title = title
        self.step = step
        self.totalSteps = totalSteps
        self.description = description
        self.isMinimized = isMinimized
        self.onRequestMinimize = onRequestMinimize
        self.isMinimizable = isMinimizable
        self.content = content
        self.buttons = buttons
    }

    var body: some View {
        CollapsibleOverlayShell(
            backgroundOpacity: 0.7,
            isMinimized: isMinimized,
            isMinimizable: isMinimizable,
            onRequestMinimize: onRequestMinimize
        ) {
            VStack(spacing: 0) {
                Spacer()
                VStack(spacing: Spacing.md) {
                    // 標題
                    HStack(spacing: Spacing.xs) {
                        Text(icon).font(.title)
                        Text(title)
                            .font(Typography.headlineSmall)
                            .fontWeight(.bold)
                            .foregroundStyle(Theme.textPrimary)
                    }

                    if let step,
                       let totalSteps,
                       totalSteps > 1 {
                        stepIndicator(step: step, totalSteps: totalSteps)
                    }

                    Text(description)
                        .font(Typography.bodyMedium)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)

                    content()
                    buttons()
                }
                .padding(Spacing.xl)
                .background(
                    RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                        .fill(Theme.backgroundPrimary.opacity(0.95))
                        .overlay(
                            RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                                .stroke(
                                    LinearGradient(
                                        colors: [Theme.accent.opacity(0.4), Theme.accent.opacity(0.1)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 2
                                )
                        )
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .offset(y: showContent ? 0 : 300)
            .opacity(showContent ? 1 : 0)
        }
        .animation(Theme.springAnimation, value: showContent)
        .onAppear { showContent = true }
    }

    @ViewBuilder
    private func stepIndicator(step: Int, totalSteps: Int) -> some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(1...totalSteps, id: \.self) { index in
                Circle()
                    .fill(index <= step ? Theme.accent : Theme.textTertiary.opacity(0.35))
                    .frame(width: 8, height: 8)

                if index < totalSteps {
                    Capsule()
                        .fill(index < step ? Theme.accent : Theme.textTertiary.opacity(0.25))
                        .frame(width: 14, height: 2)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("步驟 \(step)，共 \(totalSteps) 步")
    }
}
