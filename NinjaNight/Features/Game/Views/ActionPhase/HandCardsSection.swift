//
//  HandCardsSection.swift
//  NinjaNight
//
//  行動階段 - 手牌區域
//  解耦版：使用參數注入取代 GameViewModel 依賴
//  P2 增強：長按查閱、emoji + 漸層背景、選中 bounce
//

import SwiftUI

// MARK: - HandCardsSection

/// 行動階段的手牌區域
/// 封裝手牌顯示和選擇邏輯
struct HandCardsSection: View {
    let cards: [NinjaCard]
    @Binding var selectedIndices: Set<Int>
    let availableCardType: NinjaCardType?
    let highlightedIndices: Set<Int>  // 被攻擊時反制牌高亮
    let cardHeight: CGFloat
    let cardWidth: CGFloat

    /// 長按查閱卡牌資訊
    @State private var longPressedCard: NinjaCard?

    var body: some View {
        FixedHandCardsView(
            cards: cards,
            selectedIndices: selectedIndices,
            availableCardType: availableCardType,
            highlightedIndices: highlightedIndices,
            cardHeight: cardHeight,
            cardWidth: cardWidth,
            onToggleSelect: { index in
                if selectedIndices.contains(index) {
                    selectedIndices.remove(index)
                } else {
                    selectedIndices.insert(index)
                }
            },
            onLongPress: { card in
                let impact = UIImpactFeedbackGenerator(style: .light)
                impact.impactOccurred()
                longPressedCard = card
            }
        )
        .sheet(item: $longPressedCard) { card in
            cardDetailSheet(card: card)
        }
    }
    
    // MARK: - Card Detail Sheet
    
    @ViewBuilder
    private func cardDetailSheet(card: NinjaCard) -> some View {
        NavigationView {
            VStack(spacing: Spacing.lg) {
                // 卡牌 emoji + 名稱
                VStack(spacing: Spacing.sm) {
                    Text(card.type.emoji)
                        .font(.system(size: 60))
                    
                    Text(card.type.displayName)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(card.type.themeColor)

                    if card.type.isPassiveCard {
                        Text("被動")
                            .font(.subheadline)
                            .foregroundColor(Theme.textSecondary)
                    } else if card.type.isCounterCard {
                        Text("反制")
                            .font(.subheadline)
                            .foregroundColor(Theme.textSecondary)
                    }
                }
                
                // 卡牌效果描述
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("效果說明")
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text(card.effectDescription)
                        .font(.body)
                        .foregroundColor(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                
                Spacer()
            }
            .padding(.top, Spacing.lg)
            .background(Theme.backgroundPrimary)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("關閉") { longPressedCard = nil }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Fixed Hand Cards View

/// 固定槽位的手牌顯示視圖
struct FixedHandCardsView: View {
    let cards: [NinjaCard]
    let selectedIndices: Set<Int>
    let availableCardType: NinjaCardType?
    let highlightedIndices: Set<Int>
    let cardHeight: CGFloat
    let cardWidth: CGFloat
    let onToggleSelect: (Int) -> Void
    let onLongPress: (NinjaCard) -> Void

    private let slotCount = 2  // 固定槽位數

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<slotCount, id: \.self) { slotIndex in
                slotView(for: slotIndex)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
    
    @ViewBuilder
    private func slotView(for slotIndex: Int) -> some View {
        if slotIndex < cards.count {
            let card = cards[slotIndex]
            let isSelected = selectedIndices.contains(slotIndex)
            let canSelect = availableCardType != nil && availableCardType == card.type
            let isVisible = availableCardType == nil || availableCardType == card.type

            FixedSlotCardView(
                card: card,
                isSelected: isSelected,
                isAvailable: isVisible,
                isHighlighted: highlightedIndices.contains(slotIndex),
                cardHeight: cardHeight,
                cardWidth: cardWidth,
                onTap: {
                    if canSelect {
                        onToggleSelect(slotIndex)
                    }
                },
                onLongPress: { onLongPress(card) }
            )
        } else {
            HandCardEmptySlotView(cardHeight: cardHeight, cardWidth: cardWidth)
        }
    }
}

// MARK: - Fixed Slot Card View

/// 單張卡牌槽位視圖
/// 行動階段手牌卡片：使用統一的 NinjaCardView 視覺
struct FixedSlotCardView: View {
    let card: NinjaCard
    let isSelected: Bool
    let isAvailable: Bool
    let isHighlighted: Bool
    let cardHeight: CGFloat
    let cardWidth: CGFloat
    let onTap: () -> Void
    let onLongPress: () -> Void
    
    @State private var highlightPulse = false
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            NinjaCardView(
                card: card,
                isSelected: isSelected,
                isDisabled: !isAvailable,
                selectionStyle: .subtle,
                cardWidth: cardWidth,
                cardHeight: cardHeight,
                onTap: onTap
            )
            .scaleEffect(isHighlighted && highlightPulse ? 1.03 : 1.0)

            if !isAvailable {
                Text("不可用")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .padding(6)
            }
        }
        .overlay(
            // 反制牌高亮脈衝邊框
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    LinearGradient(
                        colors: [Color.yellow, Color.orange],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 3
                )
                .shadow(color: Color.yellow.opacity(highlightPulse ? 0.8 : 0.3), radius: highlightPulse ? 8 : 4)
                .opacity(isHighlighted ? 1 : 0)
        )
        .onChange(of: isHighlighted) { _, newValue in
            if newValue {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                    highlightPulse = true
                }
            } else {
                highlightPulse = false
            }
        }
        .onAppear {
            if isHighlighted {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                    highlightPulse = true
                }
            }
        }
        .onLongPressGesture(minimumDuration: 0.5) {
            onLongPress()
        }
    }
}

// MARK: - Hand Card Empty Slot View

/// 空卡牌槽位視圖
struct HandCardEmptySlotView: View {
    let cardHeight: CGFloat
    let cardWidth: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .stroke(Color.gray.opacity(0.3), style: StrokeStyle(lineWidth: 2, dash: [6]))
            .frame(width: cardWidth, height: cardHeight)
            .overlay(
                Image(systemName: "rectangle.slash")
                    .font(.title3)
                    .foregroundColor(.gray.opacity(0.3))
            )
    }
}


// MARK: - Preview Helpers

#if DEBUG
private let previewCards = [
    NinjaCard(type: .spy, number: 1),
    NinjaCard(type: .jonin, number: 2)
]

// MARK: - 自適應尺寸計算（與 ActionPhaseView 邏輯同步）
// compact 高度下 handRowHeight = 112, 卡牌高度 = handRowHeight - 8(top padding)

#Preview("iPhone 16 標準（totalHeight 657pt）") {
    let cardH: CGFloat = 104
    let cardW = cardH * (70.0 / 95.0)
    return ZStack(alignment: .bottom) {
        Color.black.ignoresSafeArea()
        VStack(spacing: 0) {
            Spacer()
            // 模擬手牌區
            FixedHandCardsView(
                cards: previewCards,
                selectedIndices: [],
                availableCardType: .spy,
                highlightedIndices: [],
                cardHeight: cardH,
                cardWidth: cardW,
                onToggleSelect: { _ in },
                onLongPress: { _ in }
            )
            .background(Color.white.opacity(0.05))
            // 模擬工具列
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 50)
        }
        // 模擬 minimized bar（距底部 66pt，高 41pt）
        VStack {
            Spacer()
            HStack {
                Image(systemName: "chevron.up.circle.fill")
                Text("密探正在偵查中")
                Spacer()
                Text("點擊展開")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(white: 0.15))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.3), lineWidth: 1.5))
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 66)
        }
    }
    .overlay(
        VStack {
            Text("卡牌高度 \(Int(cardH))pt × 寬度 \(Int(cardW))pt")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.yellow)
                .padding(6)
                .background(Color.black.opacity(0.6))
            Spacer()
        }
        .padding(.top, 8)
    )
}

#Preview("iPhone SE 小螢幕（totalHeight 548pt）") {
    let totalHeight: CGFloat = 548
    let cardH = max(totalHeight * 0.25 - 65, 50)
    let cardW = cardH * (70.0 / 95.0)
    return ZStack(alignment: .bottom) {
        Color.black.ignoresSafeArea()
        VStack(spacing: 0) {
            Spacer()
            FixedHandCardsView(
                cards: previewCards,
                selectedIndices: [0],       // 第一張已選中
                availableCardType: .spy,
                highlightedIndices: [],
                cardHeight: cardH,
                cardWidth: cardW,
                onToggleSelect: { _ in },
                onLongPress: { _ in }
            )
            .background(Color.white.opacity(0.05))
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 50)
        }
        VStack {
            Spacer()
            HStack {
                Image(systemName: "chevron.up.circle.fill")
                Text("密探正在偵查中")
                Spacer()
                Text("點擊展開").font(.caption).foregroundStyle(.secondary)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color(white: 0.15))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.3), lineWidth: 1.5)))
            .padding(.horizontal, 16).padding(.bottom, 66)
        }
    }
    .overlay(
        VStack {
            Text("SE：卡牌高度 \(Int(cardH))pt × 寬度 \(Int(cardW))pt")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.yellow)
                .padding(6)
                .background(Color.black.opacity(0.6))
            Spacer()
        }.padding(.top, 8)
    )
}

#Preview("無 minimized bar（正常狀態）") {
    let totalHeight: CGFloat = 657
    let cardH = max(totalHeight * 0.25 - 65, 50)
    let cardW = cardH * (70.0 / 95.0)
    return ZStack(alignment: .bottom) {
        Color.black.ignoresSafeArea()
        VStack(spacing: 0) {
            Spacer()
            FixedHandCardsView(
                cards: previewCards,
                selectedIndices: [],
                availableCardType: nil,     // 非選牌階段，所有牌不可用
                highlightedIndices: [1],    // 第二張反制牌高亮
                cardHeight: cardH,
                cardWidth: cardW,
                onToggleSelect: { _ in },
                onLongPress: { _ in }
            )
            .background(Color.white.opacity(0.05))
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 50)
        }
    }
    .overlay(
        VStack {
            Text("無彈窗：下方 57pt 淨空留白可見")
                .font(.caption)
                .foregroundStyle(.orange)
                .padding(6)
                .background(Color.black.opacity(0.6))
            Spacer()
        }.padding(.top, 8)
    )
}

#Preview("手牌只有 1 張（一個空槽）") {
    let totalHeight: CGFloat = 657
    let cardH = max(totalHeight * 0.25 - 65, 50)
    let cardW = cardH * (70.0 / 95.0)
    return ZStack(alignment: .bottom) {
        Color.black.ignoresSafeArea()
        VStack(spacing: 0) {
            Spacer()
            FixedHandCardsView(
                cards: [NinjaCard(type: .blindAssassin, number: 3)],
                selectedIndices: [],
                availableCardType: .blindAssassin,
                highlightedIndices: [],
                cardHeight: cardH,
                cardWidth: cardW,
                onToggleSelect: { _ in },
                onLongPress: { _ in }
            )
            .background(Color.white.opacity(0.05))
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 50)
        }
    }
}
#endif
