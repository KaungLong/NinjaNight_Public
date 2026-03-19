//
//  OverlayMinimizedBar.swift
//  NinjaNight
//
//  效果彈窗收折條（底部）
//

import SwiftUI

struct OverlayMinimizedBar: View {
    let title: String
    let onExpand: () -> Void

    @State private var glow = false

    var body: some View {
        Button(action: onExpand) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: "chevron.up.circle.fill")
                    .font(.subheadline.weight(.semibold))
                Text(title)
                    .font(Typography.labelMedium)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("點擊展開")
                    .font(Typography.captionSmall)
                    .foregroundStyle(Theme.textSecondary)
            }
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                    .fill(Theme.backgroundPrimary.opacity(0.95))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                    .stroke(Theme.accent.opacity(glow ? 0.9 : 0.35), lineWidth: 1.5)
            )
            .shadow(color: Theme.accent.opacity(glow ? 0.5 : 0.15), radius: glow ? 12 : 4, x: 0, y: 0)
        }
        .buttonStyle(.plain)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                glow = true
            }
        }
    }
}

