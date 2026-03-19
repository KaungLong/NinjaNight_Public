//
//  StatItem.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - StatItem

struct StatItem: View {
    let value: String
    let label: String
    
    var body: some View {
        VStack(spacing: Spacing.xxs) {
            Text(value)
                .font(Typography.titleMedium)
                .foregroundStyle(Theme.textPrimary)
            Text(label)
                .font(Typography.labelSmall)
                .foregroundStyle(Theme.textTertiary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    HStack(spacing: Spacing.lg) {
        StatItem(value: "42", label: "總場次")
        StatItem(value: "28", label: "勝場")
        StatItem(value: "67%", label: "勝率")
    }
    .padding()
    .background(Theme.backgroundPrimary)
}
#endif
