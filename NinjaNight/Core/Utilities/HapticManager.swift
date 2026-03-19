//
//  HapticManager.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/2/8.
//

import UIKit
import SwiftUI

// MARK: - HapticManager

/// 觸覺回饋管理器
/// 提供統一的 Haptic Feedback 介面
enum HapticManager {
    
    // MARK: - Impact Feedback
    
    /// 輕觸回饋（卡牌選擇）
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }
    
    /// 軟觸回饋
    static func soft() {
        impact(.soft)
    }
    
    /// 中等觸回饋
    static func medium() {
        impact(.medium)
    }
    
    /// 重觸回饋
    static func heavy() {
        impact(.heavy)
    }
    
    // MARK: - Notification Feedback
    
    /// 成功回饋
    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }
    
    /// 警告回饋
    static func warning() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
    }
    
    /// 錯誤回饋
    static func error() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.error)
    }
    
    // MARK: - Selection Feedback
    
    /// 選擇變更回饋（輕微）
    static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }
}

// MARK: - SwiftUI View Extension

extension View {
    /// 添加點擊觸覺回饋
    func hapticOnTap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) -> some View {
        self.simultaneousGesture(
            TapGesture().onEnded { _ in
                HapticManager.impact(style)
            }
        )
    }
}
