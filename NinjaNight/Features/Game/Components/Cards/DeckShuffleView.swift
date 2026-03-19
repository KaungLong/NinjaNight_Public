//
//  DeckShuffleView.swift
//  NinjaNight
//
//  牌堆洗牌動畫元件
//  Riffle Shuffle：分堆 → 交替插入 → 抽取頂牌
//

import SwiftUI

// MARK: - DeckShuffleView

/// 洗牌動畫視圖
/// 顯示卡背牌堆 → riffle shuffle → 抽取頂牌
struct DeckShuffleView: View {
    
    let onComplete: () -> Void
    
    // MARK: - Constants
    
    private enum Constants {
        static let cardWidth: CGFloat = 80
        static let cardHeight: CGFloat = 110
        static let cardCornerRadius: CGFloat = 10
        static let deckCount: Int = 6
    }
    
    // MARK: - Animation State
    
    @State private var phase: ShufflePhase = .idle
    
    // 每張牌的個別狀態
    @State private var cardOffsets: [CGSize]
    @State private var cardRotations: [Double]
    @State private var cardZIndices: [Double]
    @State private var cardOpacities: [Double]
    
    // 全局狀態
    @State private var deckScale: CGFloat = 0.8
    @State private var deckOpacity: Double = 0
    
    private enum ShufflePhase: Equatable {
        case idle, entering, splitting, riffling, gathering, done
    }
    
    init(onComplete: @escaping () -> Void) {
        self.onComplete = onComplete
        let count = Constants.deckCount
        _cardOffsets = State(initialValue: Array(repeating: .zero, count: count))
        _cardRotations = State(initialValue: Array(repeating: 0, count: count))
        _cardZIndices = State(initialValue: (0..<count).map { Double($0) })
        _cardOpacities = State(initialValue: Array(repeating: 1.0, count: count))
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                // 牌堆
                ForEach(0..<Constants.deckCount, id: \.self) { index in
                    cardBack
                        .offset(cardOffsets[index])
                        .rotationEffect(.degrees(cardRotations[index]))
                        .opacity(cardOpacities[index])
                        .zIndex(cardZIndices[index])
                }
            }
            .scaleEffect(deckScale)
            .opacity(deckOpacity)
            .frame(width: 220, height: 170)
            
            // 提示文字
            if phase != .done {
                Text(shuffleText)
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .animation(.easeInOut(duration: 0.2), value: phase)
            }
        }
        .onAppear {
            startAnimation()
        }
    }
    
    private var shuffleText: String {
        switch phase {
        case .idle, .entering: return "準備洗牌..."
        case .splitting, .riffling: return "洗牌中..."
        case .gathering: return "整理牌堆..."
        case .done: return ""
        }
    }
    
    // MARK: - Card Back
    
    private var cardBack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Constants.cardCornerRadius)
                .fill(
                    LinearGradient(
                        colors: [Theme.backgroundTertiary, Theme.backgroundSecondary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            RoundedRectangle(cornerRadius: Constants.cardCornerRadius)
                .strokeBorder(Theme.accent.opacity(0.3), lineWidth: 1.5)
            
            VStack(spacing: 4) {
                Text(GameEmoji.swords)
                    .font(.system(size: 20))
                Text("NN")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textTertiary.opacity(0.6))
            }
        }
        .frame(width: Constants.cardWidth, height: Constants.cardHeight)
        .shadow(color: .black.opacity(0.3), radius: 3, x: 1, y: 2)
    }
    
    // MARK: - Animation Sequence
    
    private func startAnimation() {
        let count = Constants.deckCount
        
        // 初始：牌堆疊放（微偏移）
        for i in 0..<count {
            cardOffsets[i] = CGSize(width: 0, height: CGFloat(-i) * 2)
            cardZIndices[i] = Double(i)
        }
        
        // ── 入場 ──
        phase = .entering
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            deckScale = 1.0
            deckOpacity = 1.0
        }
        
        // ── 分堆（左右分開） ──
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            HapticManager.soft()
            phase = .splitting
            
            for i in 0..<count {
                let isLeft = i < count / 2
                withAnimation(.easeOut(duration: 0.25)) {
                    cardOffsets[i] = CGSize(
                        width: isLeft ? -55 : 55,
                        height: CGFloat(isLeft ? -(i) : -(i - count/2)) * 2 - 5
                    )
                    cardRotations[i] = isLeft ? -5 : 5
                }
            }
        }
        
        // ── Riffle：交替插入 ──
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
            HapticManager.medium()
            phase = .riffling
            
            let leftIndices = Array(0..<count/2)
            let rightIndices = Array(count/2..<count)
            
            // 交替合併順序
            var mergeOrder: [Int] = []
            for i in 0..<max(leftIndices.count, rightIndices.count) {
                if i < rightIndices.count { mergeOrder.append(rightIndices[i]) }
                if i < leftIndices.count { mergeOrder.append(leftIndices[i]) }
            }
            
            // 逐張歸位，帶交錯延遲
            for (step, cardIndex) in mergeOrder.enumerated() {
                let delay = Double(step) * 0.06
                withAnimation(.spring(response: 0.25, dampingFraction: 0.65).delay(delay)) {
                    cardOffsets[cardIndex] = CGSize(
                        width: CGFloat.random(in: -2...2),
                        height: CGFloat(-step) * 2
                    )
                    cardRotations[cardIndex] = Double.random(in: -1.5...1.5)
                    cardZIndices[cardIndex] = Double(step) // 重排 zIndex
                }
            }
        }
        
        // ── 整理（歸零） ──
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) {
            HapticManager.soft()
            phase = .gathering
            
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                for i in 0..<count {
                    cardOffsets[i] = CGSize(width: 0, height: CGFloat(-i) * 2)
                    cardRotations[i] = 0
                }
            }
        }
        
        // ── 完成：牌堆就位 → callback ──
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
            phase = .done
            onComplete()
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        NNBackground()
        DeckShuffleView {
            print("Shuffle complete!")
        }
    }
}
#endif
