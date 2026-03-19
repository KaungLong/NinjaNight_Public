//
//  CounterCardOverlay.swift
//  NinjaNight
//
//  反制牌互動 Overlay - 處理被攻擊者的反制選擇
//

import SwiftUI

// MARK: - CounterCardOverlay

/// 反制牌互動 Overlay
/// 顯示在被攻擊時，讓玩家選擇使用反制牌或確認死亡
struct CounterCardOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil

    var body: some View {
        if let pending = viewModel.pendingInteraction,
           pending.status == .waiting {
            
            switch pending.type {
            case .counterAttack where pending.toPlayerId == viewModel.currentPlayer?.id:
                // 被攻擊者畫面
                let hasCounterCards = pending.data?["hasCounterCards"] == "true"
                let attackerName = viewModel.players.first { $0.id == pending.fromPlayerId }?.displayName ?? "未知"
                let cardTypeRaw = pending.data?["attackerCardType"] ?? NinjaCardType.blindAssassin.rawValue
                let cardType = NinjaCardType(rawValue: cardTypeRaw) ?? .blindAssassin
                
                if hasCounterCards {
                    // 有反制牌：顯示選擇畫面
                    CounterCardPrompt(
                        attackerName: attackerName,
                        cardType: cardType,
                        availableCounters: viewModel.myHand.filter { $0.type.isCounterCard },
                        onUseCounter: { card in
                            Task { await viewModel.submitCounterResponse(.useCounter(card)) }
                        },
                        onDecline: {
                            Task { await viewModel.submitCounterResponse(.decline) }
                        },
                        isMinimized: isMinimized,
                        onRequestMinimize: onRequestMinimize
                    )
                } else {
                    // 無反制牌：顯示確認死亡畫面
                    DeathConfirmationPrompt(
                        attackerName: attackerName,
                        cardType: cardType,
                        onConfirm: {
                            Task { await viewModel.submitCounterResponse(.confirmDeath) }
                        },
                        isMinimized: isMinimized,
                        onRequestMinimize: onRequestMinimize
                    )
                }
                
            case .reflectorNotify where pending.toPlayerId == viewModel.currentPlayer?.id:
                // 攻擊者收到還施僧反擊通知
                let targetName = viewModel.players.first { $0.id == pending.fromPlayerId }?.displayName ?? "未知"
                ReflectorNotifyPrompt(
                    targetName: targetName,
                    onConfirm: {
                        Task { await viewModel.submitReflectorConfirm() }
                    },
                    isMinimized: isMinimized,
                    onRequestMinimize: onRequestMinimize
                )
                
            default:
                EmptyView()
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        NNBackground()
        Text("CounterCardOverlay Preview")
            .foregroundStyle(Theme.textPrimary)
    }
}
#endif
