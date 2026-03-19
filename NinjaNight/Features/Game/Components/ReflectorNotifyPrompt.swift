//
//  ReflectorNotifyPrompt.swift
//  NinjaNight
//
//  攻擊者收到還施僧反擊的通知畫面
//

import SwiftUI

// MARK: - ReflectorNotifyPrompt

/// 還施僧反擊通知
/// 當攻擊者被還施僧反擊時顯示
struct ReflectorNotifyPrompt: View {
    
    // MARK: - Properties
    
    let targetName: String  // 使用還施僧的玩家
    let onConfirm: () -> Void
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil
    var isMinimizable: Bool = true
    
    // MARK: - State
    
    @State private var showAnimation = false
    
    // MARK: - Body
    
    var body: some View {
        CollapsibleOverlayShell(
            backgroundOpacity: 0.85,
            isMinimized: isMinimized,
            isMinimizable: isMinimizable,
            onRequestMinimize: onRequestMinimize
        ) {
            // 主要內容
            VStack(spacing: Spacing.lg) {
                // 還施僧圖示
                reflectorIcon
                    .scaleEffect(showAnimation ? 1.0 : 0.5)
                    .opacity(showAnimation ? 1 : 0)
                
                // 反擊資訊
                counterInfo
                    .opacity(showAnimation ? 1 : 0)
                    .offset(y: showAnimation ? 0 : 20)
                
                // 死亡提示
                deathMessage
                    .opacity(showAnimation ? 1 : 0)
                
                // 確認按鈕
                confirmButton
                    .opacity(showAnimation ? 1 : 0)
            }
            .padding(Spacing.xl)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Theme.backgroundPrimary)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Theme.reflectorColor.opacity(0.7), lineWidth: 2)
                    )
            )
            .padding(.horizontal, Spacing.lg)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                showAnimation = true
            }
        }
    }
    
    // MARK: - Reflector Icon
    
    private var reflectorIcon: some View {
        ZStack {
            Circle()
                .fill(Theme.reflectorColor.opacity(0.2))
                .frame(width: 80, height: 80)
            
            Circle()
                .stroke(Theme.reflectorColor, lineWidth: 3)
                .frame(width: 80, height: 80)
            
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 40))
                .foregroundStyle(Theme.reflectorColor)
                .symbolEffect(.pulse, options: .repeating)
        }
    }
    
    // MARK: - Counter Info
    
    private var counterInfo: some View {
        VStack(spacing: Spacing.sm) {
            Text("🪞 遭受還施僧反擊！")
                .font(Typography.headlineMedium)
                .fontWeight(.bold)
                .foregroundStyle(Theme.reflectorColor)
            
            HStack(spacing: Spacing.xs) {
                Text(targetName)
                    .fontWeight(.semibold)
                Text("使用")
                Text("🪞")
                Text("還施僧")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.reflectorColor)
                Text("反擊了你")
            }
            .font(Typography.bodyMedium)
            .foregroundStyle(Theme.textPrimary)
        }
    }
    
    // MARK: - Death Message
    
    private var deathMessage: some View {
        VStack(spacing: Spacing.xs) {
            Text("你的攻擊被反彈！")
                .font(Typography.bodyLarge)
                .foregroundStyle(Theme.textSecondary)
            
            Text("你即將被反殺死亡")
                .font(Typography.captionLarge)
                .foregroundStyle(Theme.error.opacity(0.8))
        }
        .padding(.vertical, Spacing.sm)
    }
    
    // MARK: - Confirm Button
    
    private var confirmButton: some View {
        Button {
            onConfirm()
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: "xmark.circle.fill")
                Text("確認")
            }
            .font(Typography.bodyLarge)
            .fontWeight(.semibold)
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.md)
            .background(
                LinearGradient(
                    colors: [Theme.reflectorColor, Theme.reflectorColor.opacity(0.7)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Reflector Notify") {
    ReflectorNotifyPrompt(
        targetName: "玩家B",
        onConfirm: { }
    )
}
#endif
