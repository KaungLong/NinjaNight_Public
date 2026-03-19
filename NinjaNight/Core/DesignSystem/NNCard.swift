//
//  NNCard.swift
//  NinjaNight
//
//  統一卡片元件
//  backgroundSecondary + 月光邊框
//

import SwiftUI

// MARK: - Constants

private enum NNCardConstants {
    static let cornerRadius: CGFloat = 14
    static let borderOpacity: Double = 0.2
    static let borderWidth: CGFloat = 1
}

private enum NNHighlightCardConstants {
    static let cornerRadius: CGFloat = 14
    static let glowRadius: CGFloat = 8
    static let glowOpacity: Double = 0.3
}

// MARK: - NNCard

/// 統一卡片容器
///
/// 用法：
/// ```swift
/// NNCard {
///     Text("內容")
/// }
/// ```
struct NNCard<Content: View>: View {
    
    let content: Content
    var hasBorder: Bool
    var padding: CGFloat
    init(
        hasBorder: Bool = true,
        padding: CGFloat = Spacing.md,
        @ViewBuilder content: () -> Content
    ) {
        self.hasBorder = hasBorder
        self.padding = padding
        self.content = content()
    }
    
    var body: some View {
        content
            .padding(padding)
            .background(Theme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: NNCardConstants.cornerRadius))
            .overlay {
                if hasBorder {
                    RoundedRectangle(cornerRadius: NNCardConstants.cornerRadius)
                        .stroke(
                            Theme.craneColor.opacity(NNCardConstants.borderOpacity),
                            lineWidth: NNCardConstants.borderWidth
                        )
                }
            }
    }
}

// MARK: - Highlighted Card (選中狀態)

/// 高亮卡片（選中 / 活躍狀態）
struct NNHighlightCard<Content: View>: View {
    
    let highlightColor: Color
    let content: Content
    init(
        highlightColor: Color = Theme.lotusColor,
        @ViewBuilder content: () -> Content
    ) {
        self.highlightColor = highlightColor
        self.content = content()
    }
    
    var body: some View {
        content
            .padding(Spacing.md)
            .background(Theme.backgroundTertiary)
            .clipShape(RoundedRectangle(cornerRadius: NNHighlightCardConstants.cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: NNHighlightCardConstants.cornerRadius)
                    .stroke(highlightColor.opacity(0.5), lineWidth: 1.5)
            }
            .shadow(
                color: highlightColor.opacity(NNHighlightCardConstants.glowOpacity),
                radius: NNHighlightCardConstants.glowRadius
            )
    }
}

// MARK: - View Modifier

extension View {
    /// 套用統一卡片樣式（14pt 圓角 + 月光邊框）
    func nnCardStyle(hasBorder: Bool = true) -> some View {
        self
            .background(Theme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay {
                if hasBorder {
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Theme.craneColor.opacity(0.2), lineWidth: 1)
                }
            }
    }
}
