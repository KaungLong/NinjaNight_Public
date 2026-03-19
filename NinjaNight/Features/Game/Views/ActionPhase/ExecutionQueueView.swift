//
//  ExecutionQueueView.swift
//  NinjaNight
//
//  執行隊列視覺化 — 橫向卡牌時間軸
//  顯示各子階段進度 + 當前正在執行的卡牌效果
//

import SwiftUI

// MARK: - ExecutionQueueView

/// 行動階段的執行進度時間軸
/// 顯示五個子階段 pill + 執行狀態摘要（詳細隊列在效果展示區）
struct ExecutionQueueView: View {
    let subPhase: ActionSubPhase?
    let step: ActionStep?
    let queueEntries: [ExecutionQueueEntry]  // P1-2: 完整執行佇列
    
    var body: some View {
        VStack(spacing: Spacing.xxs) {
            // 子階段進度 pills
            subPhasePills
            
            if step == .execution {
                HStack(spacing: Spacing.xxs) {
                    Circle()
                        .fill(Theme.honorTokenColor)
                        .frame(width: 6, height: 6)
                        .modifier(PulseModifier())

                    Text("執行中")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(Theme.textPrimary)

                    if !queueEntries.isEmpty {
                        Text("隊列 \(queueEntries.count) 張")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(Theme.textTertiary)
                    }
                }
            } else if step == .cardSelection {
                Text(subPhase?.description ?? "選牌中")
                    .font(Typography.captionLarge)
                    .foregroundColor(Theme.textSecondary)
            } else {
                Text("準備中...")
                    .font(Typography.captionLarge)
                    .foregroundColor(Theme.textTertiary)
            }
        }
        .padding(.horizontal, Spacing.sm)
    }
    
    // MARK: - 子階段進度 Pills
    
    private var subPhasePills: some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(ActionSubPhase.allCases, id: \.self) { phase in
                subPhasePill(phase: phase)
            }
        }
    }
    
    private func subPhasePill(phase: ActionSubPhase) -> some View {
        let isActive = phase == subPhase
        let isPast = subPhase.map { phase.rawValue < $0.rawValue } ?? false
        
        return HStack(spacing: 2) {
            Text(phase.emoji)
                .font(.system(size: 10))
            
            if isActive {
                Text(phase.shortName)
                    .font(.system(size: 9, weight: .bold))
            }
        }
        .padding(.horizontal, isActive ? 8 : 5)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(pillColor(isActive: isActive, isPast: isPast, phase: phase))
        )
        .overlay(
            Capsule()
                .stroke(isActive ? phase.themeColor.opacity(0.8) : Color.clear, lineWidth: 1)
        )
        .foregroundColor(isActive ? .white : (isPast ? Theme.textTertiary : Theme.textSecondary.opacity(0.5)))
        .animation(.easeInOut(duration: 0.3), value: subPhase)
    }
    
    private func pillColor(isActive: Bool, isPast: Bool, phase: ActionSubPhase) -> Color {
        if isActive {
            return phase.themeColor.opacity(0.7)
        } else if isPast {
            return Color.gray.opacity(0.3)
        } else {
            return Color.gray.opacity(0.15)
        }
    }
    
}

// MARK: - Pulse Modifier

private struct PulseModifier: ViewModifier {
    @State private var isPulsing = false
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(isPulsing ? 1.8 : 1.0)
            .opacity(isPulsing ? 0.3 : 1.0)
            .animation(
                .easeInOut(duration: 1.0).repeatForever(autoreverses: true),
                value: isPulsing
            )
            .onAppear { isPulsing = true }
    }
}


// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 20) {
            // 選牌階段
            ExecutionQueueView(
                subPhase: .spy,
                step: .cardSelection,
                queueEntries: []
            )
            
            Divider().background(Color.gray)
            
            // 執行階段
            ExecutionQueueView(
                subPhase: .trickster,
                step: .execution,
                queueEntries: [
                    ExecutionQueueEntry(playerId: "p2", cardId: "c1", cardType: "assassin", cardNumber: 3),
                    ExecutionQueueEntry(playerId: "p3", cardId: "c2", cardType: "spy", cardNumber: 1)
                ]
            )
        }
        .padding()
    }
}
#endif
