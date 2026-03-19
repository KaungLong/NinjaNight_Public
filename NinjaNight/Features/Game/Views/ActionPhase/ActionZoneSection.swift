//
//  SubPhaseHeaderSection.swift
//  NinjaNight
//
//  行動階段 - 子階段標題區域
//

import SwiftUI

// MARK: - SubPhaseHeaderSection

/// 行動階段的子階段標題區
/// 顯示當前子階段說明和執行中的卡牌資訊
struct SubPhaseHeaderSection: View {
    @ObservedObject var viewModel: GameViewModel
    
    var body: some View {
        Group {
            if let subPhase = viewModel.subPhase {
                VStack(spacing: 4) {
                    // 簡短說明文字
                    Text(subPhase.description)
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                    
                    // 執行階段時顯示當前執行的卡牌資訊
                    if viewModel.step == .execution, let execution = viewModel.currentExecution {
                        currentExecutionBanner(execution: execution)
                    }
                }
            } else {
                Text("準備中...")
                    .foregroundColor(.white.opacity(0.6))
            }
        }
    }
    
    /// 當前執行卡牌的橫幅
    @ViewBuilder
    private func currentExecutionBanner(execution: CurrentExecution) -> some View {
        let playerName = viewModel.players.first { $0.id == execution.playerId }?.displayName ?? "Unknown"
        let cardType = NinjaCardType(rawValue: execution.cardType)?.emoji ?? "🎴"
        let cardName = NinjaCardType(rawValue: execution.cardType)?.displayName ?? execution.cardType
        
        HStack(spacing: 6) {
            Text(cardType)
                .font(.system(size: 16))
            
            Text("\(playerName) → \(cardName) \(execution.cardNumber)")
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange.opacity(0.8))
        )
        .animation(.easeInOut(duration: 0.3), value: execution.playerId)
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 20) {
            Text("SubPhaseHeaderSection Preview")
                .foregroundColor(.white)
            
            // 模擬子階段標題樣式
            VStack(spacing: 4) {
                Text("選擇一張忍術牌出牌")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
                
                HStack(spacing: 6) {
                    Text(GameEmoji.ninja)
                        .font(.system(size: 16))
                    Text("Player1 → 上忍 1")
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.orange.opacity(0.8))
                )
            }
        }
    }
}
#endif
