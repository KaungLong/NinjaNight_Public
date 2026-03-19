//
//  CardFanView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - CardFanView

/// 扇形手牌顯示
/// 將多張卡牌以扇形方式排列，支援選擇、翻轉、逐張出現動畫
struct CardFanView: View {
    
    // MARK: - Properties
    
    let cards: [NinjaCard]
    @Binding var selectedIndex: Int?
    let flippedIndices: Set<Int>
    let visibleCount: Int?
    let usesFloatingSelection: Bool
    let onCardSelected: ((Int) -> Void)?
    
    // MARK: - Constants
    
    private let fanAngle: Double = 30  // 扇形總角度
    private let cardOverlap: CGFloat = 60  // 卡牌重疊寬度
    private let liftAmount: CGFloat = -40  // 選中時上移量
    
    // MARK: - Initialization
    
    init(
        cards: [NinjaCard],
        selectedIndex: Binding<Int?>,
        flippedIndices: Set<Int> = [],
        visibleCount: Int? = nil,
        usesFloatingSelection: Bool = false,
        onCardSelected: ((Int) -> Void)? = nil
    ) {
        self.cards = cards
        self._selectedIndex = selectedIndex
        self.flippedIndices = flippedIndices
        self.visibleCount = visibleCount
        self.usesFloatingSelection = usesFloatingSelection
        self.onCardSelected = onCardSelected
    }
    
    // MARK: - Body
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    let rotation = cardRotation(at: index)
                    let offset = cardOffset(at: index, in: geometry)
                    let isSelected = selectedIndex == index
                    let isFlipped = flippedIndices.contains(index)
                    let isVisible = visibleCount == nil || index < (visibleCount ?? 0)
                    
                    NinjaCardView(
                        card: card,
                        isSelected: isSelected,
                        isFlipped: isFlipped,
                        selectionStyle: usesFloatingSelection ? .subtle : .prominent
                    ) {
                        // 翻轉中或不可見時不可點選
                        guard !isFlipped, isVisible else { return }
                        if usesFloatingSelection {
                            onCardSelected?(index)
                        } else {
                            withAnimation(Theme.springAnimation) {
                                if selectedIndex == index {
                                    selectedIndex = nil
                                } else {
                                    selectedIndex = index
                                }
                                onCardSelected?(index)
                            }
                        }
                    }
                    .rotationEffect(.degrees(rotation))
                    .offset(x: offset.x, y: offset.y + selectedLiftOffset(isSelected: isSelected))
                    .zIndex(isSelected ? 100 : Double(index))
                    .opacity(isVisible ? 1 : 0)
                    .scaleEffect(isVisible ? 1 : 0.3)
                    .animation(Theme.springAnimation, value: isSelected)
                    .animation(.spring(response: 0.5, dampingFraction: 0.7), value: isVisible)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 200)
    }
    
    // MARK: - Layout Calculations
    
    /// 計算卡牌旋轉角度
    private func cardRotation(at index: Int) -> Double {
        let cardCount = cards.count
        guard cardCount > 1 else { return 0 }
        
        let step = fanAngle / Double(cardCount - 1)
        let startAngle = -fanAngle / 2
        return startAngle + step * Double(index)
    }
    
    /// 計算卡牌偏移量（ZStack 已置中，offset 以 0 為中心）
    private func cardOffset(at index: Int, in geometry: GeometryProxy) -> CGPoint {
        let cardCount = cards.count
        
        guard cardCount > 1 else {
            return CGPoint(x: 0, y: 0)
        }
        
        let midIndex = Double(cardCount - 1) / 2.0
        let x = (Double(index) - midIndex) * Double(cardOverlap)
        
        // 弧形排列的 Y 偏移
        let distance = abs(Double(index) - midIndex)
        let yOffset = distance * distance * 5
        
        return CGPoint(x: x, y: yOffset)
    }

    private func selectedLiftOffset(isSelected: Bool) -> CGFloat {
        guard !usesFloatingSelection else { return 0 }
        return isSelected ? liftAmount : 0
    }
}

// MARK: - Preview

#Preview("Fan of 3 Cards") {
    @Previewable @State var selected: Int? = nil
    
    VStack {
        Text("選中: \(selected.map { String($0) } ?? "無")")
            .font(Typography.bodyMedium)
        
        CardFanView(
            cards: [
                NinjaCard(type: .spy, number: 1),
                NinjaCard(type: .hermit, number: 4),
                NinjaCard(type: .trickster, number: 2)
            ],
            selectedIndex: $selected
        )
    }
    .padding()
    .background(Color.black.opacity(0.8))
}

#Preview("Fan of 5 Cards") {
    @Previewable @State var selected: Int? = 2
    
    CardFanView(
        cards: [
            NinjaCard(type: .spy, number: 1),
            NinjaCard(type: .hermit, number: 4),
            NinjaCard(type: .jonin, number: 5),
            NinjaCard(type: .blindAssassin, number: 3),
            NinjaCard(type: .martyr, number: 0)
        ],
        selectedIndex: $selected
    )
    .padding()
    .background(Color.black.opacity(0.8))
}
