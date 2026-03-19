//
//  Typography.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - Typography

/// 字體系統
/// 定義 App 內所有文字樣式
enum Typography {
    
    // MARK: - Display
    
    /// 超大標題
    static let displayLarge = Font.system(size: 57, weight: .bold, design: .rounded)
    static let displayMedium = Font.system(size: 45, weight: .bold, design: .rounded)
    static let displaySmall = Font.system(size: 36, weight: .bold, design: .rounded)
    
    // MARK: - Headline
    
    /// 標題
    static let headlineLarge = Font.system(size: 32, weight: .semibold, design: .rounded)
    static let headlineMedium = Font.system(size: 28, weight: .semibold, design: .rounded)
    static let headlineSmall = Font.system(size: 24, weight: .semibold, design: .rounded)
    
    // MARK: - Title
    
    /// 副標題
    static let titleLarge = Font.system(size: 22, weight: .medium)
    static let titleMedium = Font.system(size: 18, weight: .medium)
    static let titleSmall = Font.system(size: 16, weight: .medium)
    
    // MARK: - Body
    
    /// 內文
    static let bodyLarge = Font.system(size: 16, weight: .regular)
    static let bodyMedium = Font.system(size: 14, weight: .regular)
    static let bodySmall = Font.system(size: 12, weight: .regular)
    
    // MARK: - Label
    
    /// 標籤
    static let labelLarge = Font.system(size: 14, weight: .medium)
    static let labelMedium = Font.system(size: 12, weight: .medium)
    static let labelSmall = Font.system(size: 10, weight: .medium)
    
    // MARK: - Game Specific
    
    /// 遊戲專用字體
    static let cardNumber = Font.system(size: 48, weight: .bold, design: .rounded)
    static let cardTitle = Font.system(size: 18, weight: .bold, design: .rounded)
    static let countdown = Font.system(size: 72, weight: .heavy, design: .rounded)
    static let playerName = Font.system(size: 16, weight: .semibold)
    static let roomCode = Font.system(size: 36, weight: .bold, design: .monospaced)
    
    // MARK: - Caption
    
    /// 說明文字
    static let captionLarge = Font.system(size: 13, weight: .regular)
    static let captionMedium = Font.system(size: 11, weight: .regular)
    static let captionSmall = Font.system(size: 10, weight: .regular)
}

// MARK: - Text Style Modifier

extension View {
    /// 套用標題樣式
    func titleStyle() -> some View {
        self.font(Typography.titleLarge)
            .foregroundStyle(Theme.textPrimary)
    }
    
    /// 套用內文樣式
    func bodyStyle() -> some View {
        self.font(Typography.bodyMedium)
            .foregroundStyle(Theme.textSecondary)
    }
    
    /// 套用標籤樣式
    func labelStyle() -> some View {
        self.font(Typography.labelMedium)
            .foregroundStyle(Theme.textTertiary)
    }
}
