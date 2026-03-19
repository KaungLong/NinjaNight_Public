//
//  HonorTokenRectCard.swift
//  NinjaNight
//
//  長方形榮譽標記卡片（計分階段/標記清單共用）
//

import SwiftUI

struct HonorTokenRectCard: View {
    enum SizeStyle {
        case compact
        case regular
    }

    let token: HonorToken
    var isNewThisRound: Bool = false
    var sizeStyle: SizeStyle = .compact

    private var gradientColors: [Color] {
        switch token.value {
        case .two:
            return [Color(hex: "#CD7F32").opacity(0.92), Color(hex: "#8C6239").opacity(0.75)] // 銅
        case .three:
            return [Color(hex: "#D7DBE0").opacity(0.94), Color(hex: "#8E9AA6").opacity(0.74)] // 銀
        case .four:
            return [Color(hex: "#FFE082").opacity(0.96), Color(hex: "#C9A227").opacity(0.78)] // 金
        }
    }

    private var borderColor: Color {
        switch token.value {
        case .two:
            return Color(hex: "#B87333").opacity(0.9)
        case .three:
            return Color(hex: "#C0C0C0").opacity(0.95)
        case .four:
            return Color(hex: "#FFD700").opacity(0.96)
        }
    }
    
    private var contentColor: Color {
        switch token.value {
        case .two:
            return Theme.textPrimary
        case .three, .four:
            return Theme.backgroundPrimary.opacity(0.9)
        }
    }

    private var iconSize: CGFloat {
        sizeStyle == .compact ? 24 : 28
    }

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ninjaMark

            Text("\(token.value.rawValue)分")
                .font(sizeStyle == .compact ? Typography.titleSmall : Typography.titleMedium)
                .foregroundStyle(contentColor)
                .fontWeight(.bold)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, sizeStyle == .compact ? Spacing.xs : Spacing.sm)
        .frame(width: sizeStyle == .compact ? 104 : nil, height: sizeStyle == .compact ? 54 : 62)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(
                    LinearGradient(
                        colors: gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .stroke(borderColor, lineWidth: isNewThisRound ? 1.8 : 1.15)
                )
        )
        .shadow(color: borderColor.opacity(isNewThisRound ? 0.4 : 0.25), radius: 6, x: 0, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("榮譽標記\(token.value.rawValue)分\(isNewThisRound ? "，本輪新獲得" : "")")
    }

    private var ninjaMark: some View {
        ZStack {
            Circle()
                .fill(Theme.backgroundPrimary.opacity(0.35))
                .frame(width: iconSize + 8, height: iconSize + 8)

            Image(systemName: "scope")
                .font(.system(size: iconSize, weight: .bold))
                .foregroundStyle(contentColor)

            Text("忍")
                .font(.system(size: sizeStyle == .compact ? 9 : 10, weight: .bold))
                .foregroundStyle(Theme.honorTokenColor)
                .offset(y: iconSize * 0.45)
        }
    }
}
