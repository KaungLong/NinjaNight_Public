//
//  FactionTag.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - FactionTag

/// 陣營標籤元件
struct FactionTag: View {
    let faction: Faction
    
    var body: some View {
        HStack(spacing: Spacing.xxs) {
            Text(faction.emoji)
            Text(faction.displayName)
                .font(Typography.labelSmall)
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(Theme.color(for: faction).opacity(0.15))
        .clipShape(Capsule())
        .foregroundStyle(Theme.color(for: faction))
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    HStack(spacing: Spacing.sm) {
        FactionTag(faction: .lotus)
        FactionTag(faction: .crane)
        FactionTag(faction: .ronin)
    }
    .padding()
    .background(Theme.backgroundPrimary)
}
#endif
