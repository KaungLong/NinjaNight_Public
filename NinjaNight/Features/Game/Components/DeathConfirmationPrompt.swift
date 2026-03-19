//
//  DeathConfirmationPrompt.swift
//  NinjaNight
//
//  無反制牌時的死亡確認畫面
//

import SwiftUI

// MARK: - DeathConfirmationPrompt

/// 死亡確認提示
/// 當玩家被攻擊且沒有反制牌時顯示
struct DeathConfirmationPrompt: View {
    
    // MARK: - Properties
    
    let attackerName: String
    let cardType: NinjaCardType
    let onConfirm: () -> Void
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil
    var isMinimizable: Bool = true
    
    // MARK: - State
    
    @State private var showAnimation = false
    
    // MARK: - Body
    
    var body: some View {
        CollapsibleOverlayShell(
            backgroundOpacity: 0.8,
            isMinimized: isMinimized,
            isMinimizable: isMinimizable,
            onRequestMinimize: onRequestMinimize
        ) {
            // 主要內容
            VStack(spacing: Spacing.lg) {
                // 骷髏圖示
                deathIcon
                    .scaleEffect(showAnimation ? 1.0 : 0.5)
                    .opacity(showAnimation ? 1 : 0)
                
                // 攻擊資訊
                attackInfo
                    .opacity(showAnimation ? 1 : 0)
                    .offset(y: showAnimation ? 0 : 20)
                
                // 無反制牌提示
                noCounterMessage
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
                            .stroke(Color.gray.opacity(0.5), lineWidth: 2)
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
    
    // MARK: - Death Icon
    
    private var deathIcon: some View {
        ZStack {
            Circle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: 80, height: 80)
            
            Circle()
                .stroke(Color.gray, lineWidth: 3)
                .frame(width: 80, height: 80)
            
            Image(systemName: "person.fill.xmark")
                .font(.system(size: 36))
                .foregroundStyle(Theme.textTertiary)
        }
    }
    
    // MARK: - Attack Info
    
    private var attackInfo: some View {
        VStack(spacing: Spacing.sm) {
            Text("你被攻擊了！")
                .font(Typography.headlineMedium)
                .fontWeight(.bold)
                .foregroundStyle(Theme.textPrimary)
            
            HStack(spacing: Spacing.xs) {
                Text(attackerName)
                    .fontWeight(.semibold)
                Text("使用")
                Text(cardType.emoji)
                Text(cardType.displayName)
                    .fontWeight(.semibold)
                Text("攻擊你")
            }
            .font(Typography.bodyMedium)
            .foregroundStyle(Theme.textPrimary)
        }
    }
    
    // MARK: - No Counter Message
    
    private var noCounterMessage: some View {
        VStack(spacing: Spacing.xs) {
            Text("你沒有反制牌可用")
                .font(Typography.bodyLarge)
                .foregroundStyle(Theme.textTertiary)
            
            Text("只能接受死亡")
                .font(Typography.captionLarge)
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.vertical, Spacing.sm)
    }
    
    // MARK: - Confirm Button
    
    private var confirmButton: some View {
        Button {
            onConfirm()
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: "checkmark.circle.fill")
                Text("確認死亡")
            }
            .font(Typography.bodyLarge)
            .fontWeight(.semibold)
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.md)
            .background(
                LinearGradient(
                    colors: [Color.gray, Color.gray.opacity(0.7)],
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
#Preview("Death Confirmation") {
    DeathConfirmationPrompt(
        attackerName: "玩家A",
        cardType: .blindAssassin,
        onConfirm: { }
    )
}
#endif
