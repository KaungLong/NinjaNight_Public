//
//  HonorTokenView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import SwiftUI

// MARK: - HonorTokenView

/// 單個榮譽標記視圖
struct HonorTokenView: View {

    // MARK: - Properties

    let token: HonorToken
    let showValue: Bool  // 是否顯示分數（只有自己能看到）
    let size: TokenSize

    // MARK: - Initialization

    init(token: HonorToken, showValue: Bool = false, size: TokenSize = .medium) {
        self.token = token
        self.showValue = showValue
        self.size = size
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            // 底座
            Circle()
                .fill(
                    LinearGradient(
                        colors: [tokenColor, tokenColor.opacity(0.7)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size.dimension, height: size.dimension)

            // 邊框
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.5), tokenColor.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: size.borderWidth
                )
                .frame(width: size.dimension, height: size.dimension)

            // 內容
            if showValue {
                Text("\(token.value.rawValue)")
                    .font(.system(size: size.fontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            } else {
                Text(GameEmoji.honorToken)
                    .font(.system(size: size.emojiSize))
            }

            // 光澤效果
            Circle()
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.4), .clear],
                        startPoint: .topLeading,
                        endPoint: .center
                    )
                )
                .frame(width: size.dimension * 0.6, height: size.dimension * 0.6)
                .offset(x: -size.dimension * 0.1, y: -size.dimension * 0.1)
        }
        .shadow(color: tokenColor.opacity(0.5), radius: size.shadowRadius, x: 0, y: 2)
    }

    // MARK: - Computed Properties

    private var tokenColor: Color {
        switch token.value {
        case .two: return Color(hex: "#CD7F32")   // 銅色
        case .three: return Color(hex: "#C0C0C0") // 銀色
        case .four: return Color(hex: "#FFD700")  // 金色
        }
    }

    // MARK: - TokenSize

    enum TokenSize {
        case small
        case medium
        case large

        var dimension: CGFloat {
            switch self {
            case .small: return 24
            case .medium: return 36
            case .large: return 48
            }
        }

        var fontSize: CGFloat {
            switch self {
            case .small: return 12
            case .medium: return 16
            case .large: return 22
            }
        }

        var emojiSize: CGFloat {
            switch self {
            case .small: return 14
            case .medium: return 20
            case .large: return 28
            }
        }

        var borderWidth: CGFloat {
            switch self {
            case .small: return 1.5
            case .medium: return 2
            case .large: return 3
            }
        }

        var shadowRadius: CGFloat {
            switch self {
            case .small: return 2
            case .medium: return 4
            case .large: return 6
            }
        }
    }
}

// MARK: - HonorTokenStackView

/// 榮譽標記堆疊視圖（顯示玩家持有的標記數量）
struct HonorTokenStackView: View {

    // MARK: - Properties

    let count: Int
    let showDetails: Bool  // 是否顯示詳細（自己的標記）
    let tokens: [HonorToken]?

    // MARK: - Initialization

    init(count: Int, tokens: [HonorToken]? = nil, showDetails: Bool = false) {
        self.count = count
        self.tokens = tokens
        self.showDetails = showDetails
    }

    // MARK: - Body

    var body: some View {
        if count == 0 {
            emptyState
        } else if showDetails, let tokens = tokens {
            detailedView(tokens: tokens)
        } else {
            compactView
        }
    }

    // MARK: - Views

    private var emptyState: some View {
        HStack(spacing: 4) {
            Image(systemName: "circle.dashed")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.3))
            Text("0")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    private var compactView: some View {
        HStack(spacing: -8) {
            // 顯示最多 3 個重疊的標記
            ForEach(0..<min(count, 3), id: \.self) { index in
                Circle()
                    .fill(Color(hex: "#FFD700").opacity(0.8))
                    .frame(width: 20, height: 20)
                    .overlay(
                        Text(GameEmoji.honorToken)
                            .font(.system(size: 12))
                    )
                    .zIndex(Double(3 - index))
            }

            // 如果超過 3 個，顯示數字
            if count > 3 {
                Text("+\(count - 3)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .background(
                        Capsule()
                            .fill(Color(hex: "#FFD700"))
                    )
                    .offset(x: 4)
            }
        }
    }

    private func detailedView(tokens: [HonorToken]) -> some View {
        HStack(spacing: 4) {
            ForEach(tokens) { token in
                HonorTokenView(token: token, showValue: true, size: .small)
            }
        }
    }
}

// MARK: - HonorTokenBadge

/// 榮譽標記徽章（用於玩家頭像旁）
struct HonorTokenBadge: View {

    let count: Int
    let totalScore: Int?

    var body: some View {
        HStack(spacing: 2) {
            Text(GameEmoji.honorToken)
                .font(.system(size: 10))

            Text("\(count)")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)

            if let score = totalScore {
                Text("(\(score))")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            Capsule()
                .fill(Color(hex: "#FFD700").opacity(0.8))
        )
    }
}

// MARK: - Preview

#Preview("Single Token - Show Value") {
    VStack(spacing: 20) {
        HStack(spacing: 16) {
            HonorTokenView(token: HonorToken(value: .two), showValue: true, size: .large)
            HonorTokenView(token: HonorToken(value: .three), showValue: true, size: .large)
            HonorTokenView(token: HonorToken(value: .four), showValue: true, size: .large)
        }
    }
    .padding()
    .background(Color(hex: "#1A0F2E"))
}

#Preview("Single Token - Hidden Value") {
    VStack(spacing: 20) {
        HStack(spacing: 16) {
            HonorTokenView(token: HonorToken(value: .two), showValue: false, size: .large)
            HonorTokenView(token: HonorToken(value: .three), showValue: false, size: .medium)
            HonorTokenView(token: HonorToken(value: .four), showValue: false, size: .small)
        }
    }
    .padding()
    .background(Color(hex: "#1A0F2E"))
}

#Preview("Token Stack") {
    VStack(spacing: 20) {
        HonorTokenStackView(count: 0)
        HonorTokenStackView(count: 2)
        HonorTokenStackView(count: 5)
    }
    .padding()
    .background(Color(hex: "#1A0F2E"))
}

#Preview("Token Badge") {
    VStack(spacing: 16) {
        HonorTokenBadge(count: 3, totalScore: nil)
        HonorTokenBadge(count: 3, totalScore: 9)
    }
    .padding()
    .background(Color(hex: "#1A0F2E"))
}
