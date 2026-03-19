//
//  NNBackground.swift
//  NinjaNight
//
//  統一背景元件
//  深夜→夜空漸層，取代分散的 Color.black.opacity()
//

import SwiftUI

// MARK: - NNBackground

/// 全屏漸層背景
///
/// 用法：
/// ```swift
/// ZStack {
///     NNBackground()
///     // 內容
/// }
/// ```
struct NNBackground: View {
    
    var body: some View {
        LinearGradient(
            colors: [Theme.backgroundPrimary, Theme.backgroundSecondary],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

// MARK: - Overlay Background

/// 半透明覆蓋背景（用於 Modal / Overlay）
///
/// 用法：
/// ```swift
/// ZStack {
///     NNOverlayBackground()
///     // Modal 內容
/// }
/// ```
struct NNOverlayBackground: View {
    
    var opacity: Double = 0.85
    
    var body: some View {
        Theme.backgroundPrimary.opacity(opacity)
            .ignoresSafeArea()
    }
}

// MARK: - View Modifier

extension View {
    /// 套用統一漸層背景
    func nnBackground() -> some View {
        self.background {
            NNBackground()
        }
    }
    
    /// 套用半透明覆蓋背景
    func nnOverlayBackground(opacity: Double = 0.85) -> some View {
        self.background {
            NNOverlayBackground(opacity: opacity)
        }
    }
}
