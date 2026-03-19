//
//  GameExitConfirmationView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

/// 離開遊戲確認視圖
struct GameExitConfirmationView: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        ZStack {
            NNOverlayBackground()
            
            NNCard {
                VStack(spacing: Spacing.lg) {
                    Image(systemName: "door.left.hand.open")
                        .font(.system(size: 36))
                        .foregroundStyle(Theme.accentWarm)
                    
                    Text("離開遊戲")
                        .font(Typography.headlineSmall)
                        .foregroundStyle(Theme.textPrimary)
                    
                    Text("確定要離開當前遊戲嗎？\n您的遊戲進度將無法保存。")
                        .font(Typography.bodyMedium)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.textSecondary)
                    
                    HStack(spacing: Spacing.md) {
                        NNButton("繼續遊戲", style: .ghost) {
                            onCancel()
                        }
                        
                        NNButton("確認離開", style: .danger) {
                            onConfirm()
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.xl)
        }
    }
}
