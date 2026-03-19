//
//  RoundIntroView.swift
//  NinjaNight
//
//  輪數顯示畫面
//  顯示當前輪數和流派資訊，倒數後自動進入流派確認
//

import SwiftUI

// MARK: - RoundIntroView

/// 輪數顯示視圖
/// 在每輪開始時顯示輪數和流派資訊
struct RoundIntroView: View {
    @ObservedObject var viewModel: GameViewModel
    
    // MARK: - State
    
    @State private var initialCountdown: Int = AppConfigStore.shared.roundIntroCountdown
    @State private var countdown: Int = AppConfigStore.shared.roundIntroCountdown
    @State private var showContent = false
    @State private var isPulsing = false
    @State private var timer: Timer?
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            // 背景
            NNBackground()
            
            VStack(spacing: Spacing.xxl) {
                Spacer()
                
                // 輪數標題
                roundNumberSection
                    .scaleEffect(showContent ? 1 : 0.5)
                    .opacity(showContent ? 1 : 0)
                
                // 流派資訊
                factionInfoSection
                    .opacity(showContent ? 1 : 0)
                    .offset(y: showContent ? 0 : 30)
                
                Spacer()
                
                // 倒數進度
                countdownSection
                    .opacity(showContent ? 1 : 0)
            }
            .padding()
        }
        .onAppear {
            startCountdown()
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                showContent = true
            }
        }
        .onDisappear {
            stopCountdown()
        }
    }
    
    // MARK: - Round Number Section
    
    private var roundNumberSection: some View {
        VStack(spacing: Spacing.md) {
            // 裝飾線
            HStack {
                decorativeLine
                Text(GameEmoji.swords)
                    .font(.system(size: 30))
                decorativeLine
            }
            
            // 輪數大字
            Text("第 \(viewModel.round) 輪")
                .font(Typography.countdown)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Theme.warning, Theme.accentWarm],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: Theme.warning.opacity(0.5), radius: 20)
            
            // 副標題
            Text("準備開始")
                .font(Typography.headlineSmall)
                .foregroundStyle(Theme.textSecondary)
        }
    }
    
    private var decorativeLine: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [.clear, Theme.warning.opacity(0.5), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: 80, height: 2)
            .accessibilityHidden(true)
    }
    
    // MARK: - Faction Info Section
    
    private var factionInfoSection: some View {
        VStack(spacing: Spacing.lg) {
            Text("本輪流派")
                .font(Typography.titleSmall)
                .foregroundStyle(Theme.textSecondary)
            
            HStack(spacing: Spacing.lg) {
                factionCard(
                    emoji: GameEmoji.Faction.lotus,
                    name: "蓮花派",
                    count: lotusCount,
                    color: Theme.lotusColor
                )
                
                factionCard(
                    emoji: GameEmoji.Faction.crane,
                    name: "仙鶴派",
                    count: craneCount,
                    color: Theme.craneColor
                )
                
                if roninCount > 0 {
                    factionCard(
                        emoji: GameEmoji.Faction.ronin,
                        name: "浪人",
                        count: roninCount,
                        color: Theme.roninColor
                    )
                }
            }
        }
        .padding(.horizontal)
    }
    
    private func factionCard(emoji: String, name: String, count: Int, color: Color) -> some View {
        VStack(spacing: Spacing.xs) {
            Text(emoji)
                .font(.system(size: 40))
            
            Text(name)
                .font(Typography.labelLarge)
                .foregroundStyle(color)
            
            Text("×\(count)")
                .font(Typography.titleMedium)
                .foregroundStyle(Theme.textPrimary)
        }
        .frame(width: 80, height: 100)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(color.opacity(0.15))
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .stroke(color.opacity(0.4), lineWidth: 1)
                )
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name) \(count) 人")
    }
    
    // MARK: - Countdown Section
    
    private var countdownSection: some View {
        VStack(spacing: Spacing.sm) {
            // 進度條
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Theme.textTertiary.opacity(0.3))
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: countdown <= 3 ? [Theme.error, Theme.warning] : [Theme.craneColor, Theme.lotusColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geometry.size.width * CGFloat(countdown) / CGFloat(max(initialCountdown, 1)))
                        .animation(.linear(duration: 1), value: countdown)
                        .opacity(isPulsing ? 0.6 : 1.0)
                }
            }
            .frame(height: 6)
            .padding(.horizontal, Spacing.xl)
            
            // 倒數文字
            Text("\(countdown) 秒後開始")
                .font(countdown <= 3 ? Typography.labelLarge : Typography.bodyMedium)
                .foregroundStyle(countdown <= 3 ? Theme.warning : Theme.textTertiary)
                .scaleEffect(isPulsing ? 1.1 : 1.0)
        }
        .padding(.bottom, Spacing.xl)
    }
    
    // MARK: - Computed Properties
    
    private var lotusCount: Int {
        viewModel.getFactionCounts().lotus
    }
    
    private var craneCount: Int {
        viewModel.getFactionCounts().crane
    }
    
    private var roninCount: Int {
        viewModel.getFactionCounts().ronin
    }
    
    // MARK: - Timer
    
    private func startCountdown() {
        let configuredCountdown = AppConfigStore.shared.roundIntroCountdown
        initialCountdown = configuredCountdown
        countdown = configuredCountdown
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in
                if countdown > 0 {
                    countdown -= 1
                    // 最後 3 秒啟動脈動效果
                    if countdown <= 3 && countdown > 0 {
                        withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                            isPulsing = true
                        }
                    }
                } else {
                    // 倒數結束，淡出過渡
                    isPulsing = false
                    withAnimation(.easeOut(duration: 0.5)) {
                        showContent = false
                    }
                    stopCountdown()

                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(500))
                        viewModel.roundIntroTimeUp()
                    }
                }
            }
        }
    }
    
    private func stopCountdown() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - Preview

#if DEBUG
struct RoundIntroView_Previews: PreviewProvider {
    static var previews: some View {
        Text("RoundIntroView Preview")
            .preferredColorScheme(.dark)
    }
}
#endif
