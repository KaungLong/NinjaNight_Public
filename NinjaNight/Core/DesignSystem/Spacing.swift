//
//  Spacing.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - Spacing

/// 間距系統
/// 使用 4pt 基準的間距設計
enum Spacing {
    
    // MARK: - Base Unit
    
    /// 基礎單位 (4pt)
    static let unit: CGFloat = 4
    
    // MARK: - Standard Spacing
    
    /// 極小間距 (4pt)
    static let xxs: CGFloat = unit * 1      // 4
    
    /// 超小間距 (8pt)
    static let xs: CGFloat = unit * 2       // 8
    
    /// 小間距 (12pt)
    static let sm: CGFloat = unit * 3       // 12
    
    /// 中間距 (16pt)
    static let md: CGFloat = unit * 4       // 16
    
    /// 大間距 (24pt)
    static let lg: CGFloat = unit * 6       // 24
    
    /// 超大間距 (32pt)
    static let xl: CGFloat = unit * 8       // 32
    
    /// 極大間距 (48pt)
    static let xxl: CGFloat = unit * 12     // 48
    
    // MARK: - Component Specific
    
    /// 卡牌間距
    static let cardGap: CGFloat = 12
    
    /// 按鈕內間距
    static let buttonPadding: CGFloat = 16
    
    /// 畫面邊距
    static let screenPadding: CGFloat = 20
    
    /// Section 間距
    static let sectionSpacing: CGFloat = 24
    
    // MARK: - Corner Radius
    
    /// 圓角半徑
    static let radiusSmall: CGFloat = 8
    static let radiusMedium: CGFloat = 12
    static let radiusLarge: CGFloat = 16
    static let radiusXL: CGFloat = 24
    static let radiusCard: CGFloat = 12
    
    // MARK: - Shadow
    
    /// 陰影
    static let shadowRadius: CGFloat = 8
    static let shadowOffset = CGSize(width: 0, height: 4)
}

// MARK: - Padding Modifier

extension View {
    /// 標準畫面邊距
    func screenPadding() -> some View {
        self.padding(.horizontal, Spacing.screenPadding)
    }
    
    /// 卡牌容器邊距
    func cardPadding() -> some View {
        self.padding(Spacing.md)
    }
}

// MARK: - Card Style Modifier

extension View {
    /// 標準卡牌樣式
    func cardStyle() -> some View {
        self
            .background(Theme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusCard))
            .shadow(
                color: Theme.cardShadow,
                radius: Spacing.shadowRadius,
                x: Spacing.shadowOffset.width,
                y: Spacing.shadowOffset.height
            )
    }
}
