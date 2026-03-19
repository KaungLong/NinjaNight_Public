//
//      swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - DraftView

/// 輪抽畫面
/// 玩家從手牌中選擇一張保留，剩餘傳給下一位玩家
struct DraftView: View {
    
    // MARK: - Constants
    
    private enum Constants {
        static let emptyCardWidth: CGFloat = 65
        static let emptyCardHeight: CGFloat = 97
        static let phaseIndicatorSize: CGFloat = 32
    }
    
    // MARK: - Properties
    
    @ObservedObject var viewModel: DraftViewModel
    let onComplete: (() -> Void)?

    /// 多人模式：所有玩家列表（用於等待 UI）
    let allPlayers: [Player]

    /// 多人模式：已提交輪抽選擇的玩家 ID
    let submittedPlayerIds: Set<String>
    
    // MARK: - State
    
    @State private var cardsRevealed = false
    @State private var emptySlotPulse = false
    @State private var longPressedCard: NinjaCard?
    @State private var showingShuffleAnimation = true  // R1 only
    @State private var waitingViewRotation: Double = 0
    
    // 發牌 / 翻牌動畫
    @State private var flippedCardIndices: Set<Int> = []
    @State private var visibleCardCount: Int = 0
    @State private var isDealingCards = false
    @State private var dealingDeckOpacity: Double = 0
    
    // R1→R2 傳牌過場動畫
    @State private var passOutOffset: CGFloat = 0
    @State private var passOutOpacity: Double = 1.0
    @State private var receiveInOffset: CGFloat = 400
    @State private var receiveInOpacity: Double = 0
    @State private var showPassTransition = false
    
    // R2 棄牌動畫
    @State private var discardOffset: CGFloat = 0
    @State private var discardRotation: Double = 0
    @State private var discardOpacity: Double = 1.0
    @State private var showDiscardAnimation = false
    @State private var previewedHandCardIndex: Int?
    @State private var isPreviewCardExpanded = false
    @State private var showCardInfoBottomSheet = false
    @State private var showConfirmBottomSheet = false

    // MARK: - Computed Properties

    /// 是否為多人模式
    private var isMultiplayer: Bool { !allPlayers.isEmpty }

    private var activeHandCardPreview: (index: Int, card: NinjaCard)? {
        guard let index = previewedHandCardIndex,
              index >= 0,
              index < viewModel.currentHand.count else {
            return nil
        }
        return (index, viewModel.currentHand[index])
    }

    /// 補償 scaleEffect 不參與版面計算造成的視覺重疊
    private var previewCardBottomGap: CGFloat {
        guard showCardInfoBottomSheet else { return 0 }
        return Spacing.md
    }
    
    // MARK: - Initialization
    
    init(
        viewModel: DraftViewModel,
        allPlayers: [Player] = [],
        submittedPlayerIds: Set<String> = [],
        onComplete: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.allPlayers = allPlayers
        self.submittedPlayerIds = submittedPlayerIds
        self.onComplete = onComplete
    }
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            // 背景
            backgroundView
            
            VStack(spacing: 0) {
                // 頂部資訊
                headerView
                    .padding(.top, Spacing.md)
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, Spacing.sm)
                
                // 已保留的卡牌
                keptCardsSection
                    .opacity(viewModel.keptCards.isEmpty ? 0.3 : 1)
                    .animation(.spring(), value: viewModel.keptCards.count)
                    .padding(.horizontal, Spacing.md)

                // 主要內容區
                mainContent
                    .frame(maxHeight: .infinity)
            }

            // 傳牌過場動畫（R1→R2）
            if showPassTransition {
                passTransitionOverlay
            }

            // 棄牌動畫（R2 完成時）
            if showDiscardAnimation {
                discardAnimationOverlay
            }

            // 完成動畫
            if viewModel.phase == .complete {
                draftCompleteOverlay
            }

            // 手機懸浮卡牌詳情（避免與手牌同層擠壓）
            if let preview = activeHandCardPreview {
                floatingCardPreviewOverlay(index: preview.index, card: preview.card)
                    .zIndex(999)
            }
        }
        .onChange(of: viewModel.phase) { _, newPhase in
            handlePhaseChange(newPhase)
        }
        .onChange(of: viewModel.currentHand.count) { _, newCount in
            if let index = previewedHandCardIndex, index >= newCount {
                dismissCardPreview(animated: false)
            }
        }
    }

    private var waitingProgressPanel: some View {
        VStack(spacing: Spacing.md) {
            if isMultiplayer {
                WaitingPlayersView(
                    players: allPlayers,
                    submittedPlayerIds: submittedPlayerIds,
                    title: "輪抽進度"
                )
            } else {
                HStack(spacing: Spacing.sm) {
                    ProgressView()
                        .tint(Theme.accent)
                    Text("等待其他玩家...")
                        .font(Typography.bodyMedium)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding()
                .background(
                    Capsule()
                        .fill(Theme.backgroundSecondary.opacity(0.75))
                )
            }
        }
    }
    
    // MARK: - Background
    
    private var backgroundView: some View {
        ZStack {
            NNBackground()

            // 裝飾圖案
            GeometryReader { geo in
                ForEach(0..<5, id: \.self) { i in
                    Circle()
                        .stroke(Theme.accent.opacity(0.1), lineWidth: 1)
                        .frame(width: CGFloat(100 + i * 80))
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
            }
        }
    }
    
    // MARK: - Header
    
    private var headerView: some View {
        VStack(spacing: Spacing.sm) {
            // 階段進度圖示
            HStack(spacing: Spacing.xs) {
                phaseIndicator(round: 1, isCurrent: viewModel.round == 1, isComplete: viewModel.round > 1)
                progressLine(isComplete: viewModel.round > 1)
                phaseIndicator(round: 2, isCurrent: viewModel.round == 2, isComplete: viewModel.phase == .complete)
            }
            .frame(maxWidth: .infinity, alignment: .center)

            Text(draftRoundTitle)
                .font(Typography.titleMedium)
                .fontWeight(.bold)
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            phaseDescriptionView
                .font(Typography.bodyLarge)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.easeInOut, value: viewModel.phase)

            if viewModel.phase == .selectFirst || viewModel.phase == .selectSecond {
                Rectangle()
                    .fill(Theme.accent.opacity(0.22))
                    .frame(height: 1)

                draftFlowSummary
            }
        }
        .padding(Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(Theme.backgroundTertiary)
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .stroke(Theme.accent.opacity(0.25), lineWidth: 1)
                )
        )
    }

    private var draftRoundTitle: String {
        "輪抽階段 第 \(max(viewModel.round, 1)) 回合"
    }

    private var firstRoundPassCardCount: Int {
        max(viewModel.currentHand.count - 1, 1)
    }

    private var firstRoundPassCardCountText: String {
        firstRoundPassCardCount == 2 ? "兩張牌" : "\(firstRoundPassCardCount) 張牌"
    }

    @ViewBuilder
    private var phaseDescriptionView: some View {
        switch viewModel.phase {
        case .selectFirst:
            if let passTo = viewModel.passToPlayerName {
                (
                    Text("保留 1 張，剩餘\(firstRoundPassCardCountText)傳給")
                        .foregroundStyle(Theme.textSecondary)
                    +
                    Text("「\(passTo)」")
                        .foregroundStyle(Theme.accent)
                        .fontWeight(.semibold)
                )
            } else {
                Text("保留 1 張，剩餘\(firstRoundPassCardCountText)傳給下家")
                    .foregroundStyle(Theme.textSecondary)
            }
        case .selectSecond:
            if let source = viewModel.receiveFromPlayerName {
                (
                    Text("從")
                        .foregroundStyle(Theme.textSecondary)
                    +
                    Text("「\(source)」")
                        .foregroundStyle(Theme.accent)
                        .fontWeight(.semibold)
                    +
                    Text("傳來的牌中保留 1 張")
                        .foregroundStyle(Theme.textSecondary)
                )
            } else {
                Text("從上家傳來的牌中保留 1 張")
                    .foregroundStyle(Theme.textSecondary)
            }
        default:
            Text(viewModel.phaseDescription)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    // MARK: - Draft Flow Summary

    @ViewBuilder
    private var draftFlowSummary: some View {
        VStack(spacing: Spacing.xs) {
            if viewModel.phase == .selectFirst {
                if let receiveFrom = viewModel.receiveFromPlayerName {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "arrow.down.circle.fill")
                            .foregroundStyle(Theme.accent)
                        Text("下一步：收到")
                            .foregroundStyle(Theme.textSecondary)
                        Text("「\(receiveFrom)」")
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.accent)
                        Text("傳來的\(firstRoundPassCardCountText)")
                            .foregroundStyle(Theme.textSecondary)
                        Spacer()
                    }
                    .font(Typography.bodyMedium)
                }
            } else {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "trash.circle.fill")
                        .foregroundStyle(Theme.warning)
                    Text("下一步：未保留的 1 張會棄置")
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                }
                .font(Typography.bodyMedium)
            }
        }
    }

    private func phaseIndicator(round: Int, isCurrent: Bool, isComplete: Bool) -> some View {
        ZStack {
            Circle()
                .fill(isComplete ? Theme.success : (isCurrent ? Theme.accent : Theme.textTertiary.opacity(0.3)))
                .frame(width: Constants.phaseIndicatorSize, height: Constants.phaseIndicatorSize)

            if isComplete {
                Image(systemName: "checkmark")
                    .font(Typography.labelSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.textPrimary)
            } else {
                Text("\(round)")
                    .font(Typography.labelSmall)
                    .fontWeight(.bold)
                    .foregroundStyle(isCurrent ? Theme.textPrimary : Theme.textTertiary)
            }
        }
    }

    private func progressLine(isComplete: Bool) -> some View {
        Rectangle()
            .fill(isComplete ? Theme.success : Theme.textTertiary.opacity(0.3))
            .frame(width: 40, height: 2)
    }

    // MARK: - Kept Cards
    
    private var keptCardsSection: some View {
        VStack(spacing: Spacing.sm) {
            HStack {
                Label("保留進度", systemImage: "checkmark.shield.fill")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)

                Spacer()

                Text("\(viewModel.keptCards.count)/2")
                    .font(Typography.titleSmall)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.success)
                    .monospacedDigit()
            }

            HStack(spacing: Spacing.md) {
                ForEach(viewModel.keptCards) { card in
                    NinjaCardView(card: card, isSelected: false) {
                        let impact = UIImpactFeedbackGenerator(style: .light)
                        impact.impactOccurred()
                        longPressedCard = card
                    }
                    .scaleEffect(0.65)
                    .transition(.asymmetric(
                        insertion: .scale.combined(with: .opacity),
                        removal: .opacity
                    ))
                }

                // 空位占位符
                ForEach(0..<(2 - viewModel.keptCards.count), id: \.self) { _ in
                    emptyCardSlot
                }
            }
        }
        .padding()
        .nnCardStyle()
        .sheet(item: $longPressedCard) { card in
            cardDetailSheet(card: card)
                .presentationDetents([.height(220)])
                .presentationDragIndicator(.visible)
        }
    }

    private var emptyCardSlot: some View {
        RoundedRectangle(cornerRadius: Spacing.radiusSmall)
            .stroke(Theme.textTertiary.opacity(0.3), style: StrokeStyle(lineWidth: 2, dash: [5]))
            .frame(width: Constants.emptyCardWidth, height: Constants.emptyCardHeight)
            .overlay(
                Image(systemName: "plus")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.textTertiary)
                    .scaleEffect(emptySlotPulse ? 1.2 : 1)
                    .opacity(emptySlotPulse ? 0.8 : 0.4)
            )
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    emptySlotPulse = true
                }
            }
    }

    // MARK: - Main Content

    @ViewBuilder
    private var mainContent: some View {
        if showingShuffleAnimation && viewModel.round == 1 && !viewModel.isWaiting && viewModel.phase != .complete {
            // R1 洗牌動畫
            DeckShuffleView {
                // 洗牌完成 → 開始逐張發牌
                showingShuffleAnimation = false
                startDealingCards()
            }
            .transition(.opacity)
        } else if viewModel.isWaiting {
            waitingView
        } else if !viewModel.currentHand.isEmpty
                    && viewModel.phase != .complete
                    && viewModel.phase != .discarding {
            ZStack {
                // 發牌中的牌堆殘影
                if isDealingCards {
                    dealingDeckIndicator
                        .opacity(dealingDeckOpacity)
                        .transition(.opacity)
                }
                
                handSection
            }
            .transition(.asymmetric(
                insertion: viewModel.round == 2
                    ? .move(edge: .trailing).combined(with: .opacity)
                    : .opacity,
                removal: .opacity
            ))
        }
    }
    
    /// 發牌中的小牌堆指示器
    private var dealingDeckIndicator: some View {
        VStack {
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(
                            LinearGradient(
                                colors: [Theme.backgroundTertiary, Theme.backgroundSecondary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 50, height: 70)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(Theme.accent.opacity(0.2), lineWidth: 1)
                        )
                        .offset(y: CGFloat(-i) * 1.5)
                        .shadow(color: .black.opacity(0.2), radius: 2)
                }
            }
            .offset(y: -80)
            Spacer()
        }
    }
    
    // MARK: - Hand Section
    
    private var handSection: some View {
        VStack(spacing: Spacing.md) {
            // 手牌
            CardFanView(
                cards: viewModel.currentHand,
                selectedIndex: $viewModel.selectedIndex,
                flippedIndices: flippedCardIndices,
                visibleCount: isDealingCards ? visibleCardCount : nil,
                usesFloatingSelection: true,
                onCardSelected: { index in
                    guard index < viewModel.currentHand.count else { return }
                    presentCardPreview(for: index)
                }
            )
            .frame(height: 200)
        }
        .animation(.spring(), value: viewModel.selectedIndex)
        .animation(.spring(), value: flippedCardIndices)
    }

    // MARK: - Floating Card Preview

    private func floatingCardPreviewOverlay(index: Int, card: NinjaCard) -> some View {
        ZStack(alignment: .bottom) {
            NNOverlayBackground(opacity: 0.55)
                .onTapGesture {
                    dismissCardPreview()
                }

            VStack(spacing: Spacing.md) {
                NinjaCardView(
                    card: card,
                    isSelected: true,
                    selectionStyle: .subtle
                )
                .scaleEffect(isPreviewCardExpanded ? 1.32 : 0.84)
                .padding(.bottom, previewCardBottomGap)
                .shadow(color: card.type.themeColor.opacity(0.28), radius: 16, x: 0, y: 10)
                .animation(.spring(response: 0.34, dampingFraction: 0.78), value: isPreviewCardExpanded)
                .transition(.scale(scale: 0.72).combined(with: .opacity))

                if showCardInfoBottomSheet {
                    VStack(spacing: Spacing.xs) {
                        HStack {
                            Text("卡牌資訊")
                                .font(Typography.titleMedium)
                                .fontWeight(.semibold)
                                .foregroundStyle(Theme.textPrimary)
                            Spacer()
                            Button {
                                dismissCardPreview()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                            .buttonStyle(.plain)
                        }

                        Text(card.detailedDisplayText)
                            .font(Typography.titleMedium)
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Text(card.effectDescription)
                            .font(Typography.bodyLarge)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(Spacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                            .fill(Theme.cardBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                                    .stroke(card.type.themeColor.opacity(0.35), lineWidth: 1)
                            )
                    )
                    .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if showConfirmBottomSheet {
                    VStack(spacing: Spacing.sm) {
                        Text("將保留：\(card.displayText)")
                            .font(Typography.bodyLarge)
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Button {
                            confirmSelectionFromPreview()
                        } label: {
                            HStack(spacing: Spacing.xs) {
                                Image(systemName: "checkmark.circle.fill")
                                Text(viewModel.confirmButtonText)
                            }
                            .font(Typography.titleMedium)
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Spacing.md)
                            .background(
                                LinearGradient(
                                    colors: [Theme.accent, Theme.accent.opacity(0.7)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusMedium))
                            .shadow(color: Theme.accent.opacity(0.35), radius: 8, x: 0, y: 4)
                        }
                        .disabled(!viewModel.canConfirm)
                        .opacity(viewModel.canConfirm ? 1 : 0.45)
                    }
                    .padding(Spacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                            .fill(Theme.cardBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                                    .stroke(Theme.accent.opacity(0.3), lineWidth: 1)
                            )
                    )
                    .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.lg)
            .frame(maxWidth: 380)
        }
        .transition(.opacity)
    }

    private func presentCardPreview(for index: Int) {
        guard index < viewModel.currentHand.count else { return }

        HapticManager.selection()
        viewModel.selectCard(at: index)
        previewedHandCardIndex = index
        isPreviewCardExpanded = false
        showCardInfoBottomSheet = false
        showConfirmBottomSheet = false

        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
            isPreviewCardExpanded = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            guard previewedHandCardIndex == index else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                showCardInfoBottomSheet = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            guard previewedHandCardIndex == index else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                showConfirmBottomSheet = true
            }
        }
    }

    private func confirmSelectionFromPreview() {
        guard viewModel.canConfirm else {
            HapticManager.warning()
            return
        }

        HapticManager.medium()
        dismissCardPreview(animated: false)
        withAnimation(.spring()) {
            viewModel.confirmSelection()
        }
    }

    private func dismissCardPreview(animated: Bool = true) {
        let clearState = {
            previewedHandCardIndex = nil
            isPreviewCardExpanded = false
            showCardInfoBottomSheet = false
            showConfirmBottomSheet = false
        }

        if animated {
            withAnimation(.easeInOut(duration: 0.2)) {
                clearState()
            }
        } else {
            clearState()
        }
    }

    /// 長按保留卡牌時顯示的詳細資訊 Sheet
    private func cardDetailSheet(card: NinjaCard) -> some View {
        VStack(spacing: Spacing.md) {
            // 卡片視覺
            NinjaCardView(card: card, isSelected: false)
                .scaleEffect(0.8)
                .frame(height: 120)
            
            // 卡片資訊
            VStack(spacing: Spacing.xs) {
                HStack {
                    Text(card.type.emoji)
                        .font(.system(size: 28))
                    Text(card.detailedDisplayText)
                        .font(Typography.titleMedium)
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.textPrimary)
                }

                Text(card.effectDescription)
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity)
        .background(Theme.backgroundPrimary)
    }
    
    // MARK: - Waiting View
    
    private var waitingView: some View {
        VStack(spacing: Spacing.lg) {
            // 傳牌指示
            ZStack {
                Circle()
                    .stroke(Theme.accent.opacity(0.3), lineWidth: 2)
                    .frame(width: 100, height: 100)

                Circle()
                    .trim(from: 0, to: 0.3)
                    .stroke(Theme.accent, lineWidth: 3)
                    .frame(width: 100, height: 100)
                    .rotationEffect(.degrees(waitingViewRotation))

                Text("📨")
                    .font(.system(size: 40))
            }

            Text("等待其他玩家完成輪抽")
                .font(Typography.titleSmall)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.textSecondary)

            waitingProgressPanel
        }
        .padding(.vertical, Spacing.xxl)
        .onAppear {
            withAnimation(.linear(duration: 2).repeatForever(autoreverses: false)) {
                waitingViewRotation = 360
            }
        }
    }

    // MARK: - Pass Transition Overlay (R1→R2)

    private var passTransitionOverlay: some View {
        ZStack {
            NNOverlayBackground(opacity: 0.6)

            // 傳出的牌（向左飛出）
            HStack(spacing: Spacing.sm) {
                ForEach(0..<2, id: \.self) { _ in
                    cardBackMini
                }
            }
            .offset(x: passOutOffset)
            .opacity(passOutOpacity)

            // 接收的牌（從右飛入）
            HStack(spacing: Spacing.sm) {
                ForEach(0..<2, id: \.self) { _ in
                    cardBackMini
                }
            }
            .offset(x: receiveInOffset)
            .opacity(receiveInOpacity)

            // 中央文字
            VStack(spacing: Spacing.sm) {
                if passOutOpacity > 0.5 {
                    HStack(spacing: Spacing.xs) {
                        Text("📤")
                            .font(.system(size: 32))
                        Text("傳給\(viewModel.passToPlayerName ?? "下家")")
                            .font(Typography.bodyLarge)
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .transition(.opacity)
                }
                if receiveInOpacity > 0.5 {
                    HStack(spacing: Spacing.xs) {
                        Text("📨")
                            .font(.system(size: 32))
                        Text("從\(viewModel.receiveFromPlayerName ?? "上家")接收")
                            .font(Typography.bodyLarge)
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.accent)
                    }
                    .transition(.opacity)
                }
            }
            .offset(y: 80)
        }
        .transition(.opacity)
    }

    /// 迷你卡背（過場動畫用）
    private var cardBackMini: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    LinearGradient(
                        colors: [Theme.backgroundTertiary, Theme.backgroundSecondary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Theme.accent.opacity(0.3), lineWidth: 1)
            Text(GameEmoji.swords)
                .font(.system(size: 16))
        }
        .frame(width: 55, height: 80)
        .shadow(color: .black.opacity(0.3), radius: 3)
    }

    // MARK: - Discard Animation Overlay

    private var discardAnimationOverlay: some View {
        ZStack {
            NNOverlayBackground(opacity: 0.5)

            VStack(spacing: Spacing.lg) {
                // 棄牌飛出
                HStack(spacing: Spacing.sm) {
                    cardBackMini
                }
                .offset(y: discardOffset)
                .rotationEffect(.degrees(discardRotation))
                .opacity(discardOpacity)

                Text("🗑️ 棄置剩餘卡牌")
                    .font(Typography.bodyLarge)
                    .foregroundStyle(Theme.textSecondary)
                    .opacity(discardOpacity)
            }
        }
        .transition(.opacity)
    }

    // MARK: - Complete Overlay

    private var draftCompleteOverlay: some View {
        ZStack {
            NNOverlayBackground(opacity: 0.7)

            VStack(spacing: Spacing.xl) {
                Text("✅")
                    .font(.system(size: 80))

                Text("輪抽完成！")
                    .font(Typography.titleLarge)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.textPrimary)

                // 最終手牌展示
                HStack(spacing: Spacing.md) {
                    ForEach(viewModel.keptCards) { card in
                        NinjaCardView(card: card, isSelected: false)
                            .scaleEffect(0.8)
                    }
                }

                Text("準備進入行動階段...")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding()
        }
        .transition(.opacity)
    }

    // MARK: - Phase Change Handler

    private func handlePhaseChange(_ phase: DraftPhase) {
        dismissCardPreview(animated: false)

        switch phase {
        case .waitingForPass:
            // R1 確認後 — 剩餘牌翻背面 → 傳牌過場
            startFlipAndPass()
        case .selectSecond:
            // R2 入場：卡片翻背進入，再翻正
            startR2RevealCards()
        case .discarding:
            // R2 棄牌：剩餘牌翻背 → 飛出
            startFlipAndDiscard()
        case .complete:
            // 清除翻牌狀態，避免殘影動畫
            flippedCardIndices = []
            showDiscardAnimation = false
            showPassTransition = false
            onComplete?()
        default:
            break
        }
    }

    // MARK: - R1 發牌動畫

    /// 洗牌完成後，逐張從牌堆抽出並翻正
    private func startDealingCards() {
        let cardCount = viewModel.currentHand.count
        guard cardCount > 0 else { return }
        
        isDealingCards = true
        visibleCardCount = 0
        flippedCardIndices = Set(0..<cardCount) // 全部蓋著
        
        // 顯示牌堆殘影
        withAnimation(.easeIn(duration: 0.3)) {
            dealingDeckOpacity = 1.0
        }
        
        // 逐張抽出 + 翻正
        for i in 0..<cardCount {
            let dealDelay = Double(i) * 0.5 + 0.3
            let flipDelay = dealDelay + 0.3
            
            // 抽出（出現，但仍蓋著）
            DispatchQueue.main.asyncAfter(deadline: .now() + dealDelay) {
                HapticManager.soft()
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    visibleCardCount = i + 1
                }
            }
            
            // 翻正
            DispatchQueue.main.asyncAfter(deadline: .now() + flipDelay) {
                HapticManager.impact(.light)
                withAnimation(Theme.flipAnimation) {
                    _ = flippedCardIndices.remove(i)
                }
            }
        }
        
        // 發牌完成
        let totalDealTime = Double(cardCount) * 0.5 + 0.8
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDealTime) {
            withAnimation(.easeOut(duration: 0.3)) {
                isDealingCards = false
                dealingDeckOpacity = 0
            }
        }
    }

    // MARK: - R1→R2 翻背 + 傳牌

    /// 剩餘牌翻回背面 → 傳牌過場動畫
    private func startFlipAndPass() {
        let handCount = viewModel.currentHand.count
        
        // 階段 1：剩餘牌翻回背面
        withAnimation(Theme.flipAnimation) {
            flippedCardIndices = Set(0..<handCount)
        }
        
        // 階段 2：傳牌過場動畫
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            passOutOffset = 0
            passOutOpacity = 1.0
            receiveInOffset = 400
            receiveInOpacity = 0
            showPassTransition = true
            
            // 牌向左飛出（傳給下家）
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                HapticManager.soft()
                withAnimation(.easeIn(duration: 0.5)) {
                    passOutOffset = -400
                    passOutOpacity = 0
                }
            }
            
            // 新牌從右飛入（從上家接收）
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                HapticManager.medium()
                withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                    receiveInOffset = 0
                    receiveInOpacity = 1.0
                }
            }
            
            // 結束過場
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                withAnimation(.easeOut(duration: 0.3)) {
                    showPassTransition = false
                }
            }
        }
    }

    // MARK: - R2 接收牌翻正

    /// R2 新牌進入時先蓋著，再逐張翻正
    private func startR2RevealCards() {
        let handCount = viewModel.currentHand.count
        
        // 先全部蓋著
        flippedCardIndices = Set(0..<handCount)
        visibleCardCount = handCount
        
        // 逐張翻正
        for i in 0..<handCount {
            let delay = 0.6 + Double(i) * 0.4
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                HapticManager.impact(.light)
                withAnimation(Theme.flipAnimation) {
                    _ = flippedCardIndices.remove(i)
                }
            }
        }
    }

    // MARK: - R2 翻背 + 棄牌

    /// 剩餘牌翻回背面 → 棄牌動畫
    private func startFlipAndDiscard() {
        let handCount = viewModel.currentHand.count
        
        // 階段 1：剩餘牌翻回背面
        withAnimation(Theme.flipAnimation) {
            flippedCardIndices = Set(0..<handCount)
        }
        
        // 階段 2：棄牌飛出動畫
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            discardOffset = 0
            discardRotation = 0
            discardOpacity = 1.0
            showDiscardAnimation = true
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                HapticManager.soft()
                withAnimation(.easeIn(duration: 0.5)) {
                    discardOffset = 300
                    discardRotation = 25
                    discardOpacity = 0
                }
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                withAnimation(.easeOut(duration: 0.3)) {
                    showDiscardAnimation = false
                }
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
private let previewPlayers: [Player] = [
    Player.mock(id: "p1", displayName: "Alice", isHost: true),
    Player.mock(id: "p2", displayName: "Bob"),
    Player.mock(id: "p3", displayName: "Charlie")
]

#Preview("Round 1 - Select First") {
    let viewModel = DraftViewModel(
        draftEngine: DraftEngine(),
        allPlayers: previewPlayers,
        playerId: "p1"
    )
    viewModel.currentHand = [
        NinjaCard(type: .spy, number: 1),
        NinjaCard(type: .hermit, number: 4),
        NinjaCard(type: .trickster, number: 2)
    ]
    viewModel.round = 1
    viewModel.phase = .selectFirst
    
    return DraftView(viewModel: viewModel)
}

#Preview("Round 2 - Select Second") {
    let viewModel = DraftViewModel(
        draftEngine: DraftEngine(),
        allPlayers: previewPlayers,
        playerId: "p1"
    )
    viewModel.currentHand = [
        NinjaCard(type: .jonin, number: 5),
        NinjaCard(type: .blindAssassin, number: 3)
    ]
    viewModel.keptCards = [
        NinjaCard(type: .spy, number: 1)
    ]
    viewModel.round = 2
    viewModel.phase = .selectSecond
    
    return DraftView(viewModel: viewModel)
}

#Preview("Waiting State") {
    let viewModel = DraftViewModel(
        draftEngine: DraftEngine(),
        allPlayers: previewPlayers,
        playerId: "p1"
    )
    viewModel.isWaiting = true
    viewModel.keptCards = [
        NinjaCard(type: .spy, number: 1)
    ]
    viewModel.round = 1
    viewModel.phase = .waitingForPass

    return DraftView(viewModel: viewModel)
}

#Preview("Complete") {
    let viewModel = DraftViewModel(
        draftEngine: DraftEngine(),
        allPlayers: previewPlayers,
        playerId: "p1"
    )
    viewModel.keptCards = [
        NinjaCard(type: .spy, number: 1),
        NinjaCard(type: .jonin, number: 5)
    ]
    viewModel.phase = .complete
    
    return DraftView(viewModel: viewModel)
}
#endif
