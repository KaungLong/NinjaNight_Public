//
//  FactionRevealPhaseView.swift
//  NinjaNight
//
//  陣營揭示階段視圖 - 顯示玩家的秘密身份
//  包含抽卡動畫、卡背翻轉、流派揭示
//

import SwiftUI

// MARK: - FactionRevealPhaseView

/// 陣營揭示階段的視圖
struct FactionRevealPhaseView: View {
    @ObservedObject var viewModel: GameViewModel
    
    // MARK: - State
    
    @State private var isConfirmed = false
    @State private var myFaction: PlayerFaction?
    @State private var isLoadingFaction = true
    @State private var loadError: String?
    
    // 動畫狀態
    @State private var animPhase: AnimPhase = .idle
    @State private var showUI = false
    @State private var showingShuffleAnimation = false
    
    /// 動畫階段枚舉
    private enum AnimPhase {
        case idle           // 初始（loading）
        case shuffling      // 洗牌動畫中
        case deckReady      // 牌堆就位
        case drawing        // 卡牌從牌堆抽出中
        case drawn          // 卡牌到達中央，等待翻轉
        case flipping       // 翻轉中
        case revealed       // 翻轉完成
    }
    
    // 衍生狀態
    private var showDeck: Bool { animPhase == .deckReady || animPhase == .drawing }
    private var isCardFlipped: Bool { animPhase == .flipping || animPhase == .revealed }
    private var cardAtCenter: Bool { animPhase == .drawn || animPhase == .flipping || animPhase == .revealed }
    
    // MARK: - Constants
    
    private enum Constants {
        static let cardWidth: CGFloat = 200
        static let cardHeight: CGFloat = 250
        static let cardCornerRadius: CGFloat = 20
        static let cardBorderWidth: CGFloat = 3
        static let controlsSectionHeight: CGFloat = 220
        // 牌堆參數
        static let deckOffsetY: CGFloat = 140     // 牌堆在卡片區域下方
        static let deckCardCount: Int = 5          // 牌堆顯示卡牌數
        static let deckFanAngle: Double = 3.0      // 每張旋轉角度
        static let deckFanOffset: CGFloat = 2.0    // 每張水平偏移
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: Spacing.lg) {
            Spacer(minLength: Spacing.sm)
            
            // 標題
            Text("你的流派")
                .font(Typography.headlineSmall)
                .fontWeight(.bold)
                .foregroundStyle(Theme.textPrimary)
            
            // 流派卡片區域
            ZStack {
                // 洗牌動畫（抽卡前播放）
                if showingShuffleAnimation {
                    DeckShuffleView {
                        showingShuffleAnimation = false
                        // 洗牌完成後接續原有 deckReady 流程
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            animPhase = .deckReady
                        }
                    }
                    .transition(.opacity)
                }
                
                // 牌堆（抽卡前/中顯示）
                if showDeck {
                    deckPile
                        .transition(.asymmetric(
                            insertion: .opacity,
                            removal: .scale(scale: 0.8).combined(with: .opacity)
                        ))
                }
                
                // 主卡片
                cardSection
            }
            .frame(height: Constants.cardHeight + 80) // 需要足夠空間容納牌堆
            
            revealControlsSection
                .frame(maxWidth: .infinity)
                .frame(height: Constants.controlsSectionHeight, alignment: .top)

            Spacer(minLength: Spacing.sm)
        }
        .padding(.horizontal, Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task {
            await loadFaction()
        }
    }

    private var revealControlsSection: some View {
        VStack(spacing: Spacing.md) {
            // 說明文字（確認後動態變化）
            Text(isConfirmed ? "等待其他玩家確認中..." : "記住你的流派，這是你的秘密身份")
                .font(Typography.bodyLarge)
                .foregroundStyle(Theme.textTertiary)
                .animation(.easeInOut(duration: 0.3), value: isConfirmed)

            // 確認按鈕或等待狀態
            confirmSection

            // 玩家進度（頭像網格）
            PlayerProgressGrid(
                players: viewModel.allPlayersPublic,
                completedIds: Set(viewModel.progress.completed),
                waitingIds: Set(viewModel.progress.waiting)
            )
            .padding(.top, Spacing.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(showUI ? 1 : 0)
        .offset(y: showUI ? 0 : 12)
        .allowsHitTesting(showUI)
        .animation(.spring(response: 0.4, dampingFraction: 0.82), value: showUI)
    }
    
    // MARK: - Card Section
    
    @ViewBuilder
    private var cardSection: some View {
        if animPhase == .shuffling {
            // 洗牌動畫中 — 隱藏主卡片，由 DeckShuffleView 顯示
            EmptyView()
        } else if isLoadingFaction {
            ProgressView()
                .scaleEffect(1.5)
                .tint(Theme.accent)
                .frame(width: Constants.cardWidth, height: Constants.cardHeight)
        } else if let error = loadError {
            // 錯誤狀態 + 重試
            VStack(spacing: Spacing.md) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(Theme.warning)
                
                Text("無法載入流派資訊")
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                
                Text(error)
                    .font(Typography.captionLarge)
                    .foregroundStyle(Theme.textTertiary)
                
                NNButton("重試", style: .secondary, icon: "arrow.clockwise") {
                    Task { await loadFaction() }
                }
                .padding(.horizontal, Spacing.xxl)
            }
            .frame(width: Constants.cardWidth, height: Constants.cardHeight)
        } else if let faction = myFaction {
            // 卡片（含抽取 + 翻轉動畫）
            drawnCard(faction: faction)
        }
    }
    
    // MARK: - Drawn Card（抽出的卡牌 + 3D 翻轉）
    
    private func drawnCard(faction: PlayerFaction) -> some View {
        ZStack {
            // 卡背（前半段顯示，到 90° 時切換）
            FactionCardBack()
                .opacity(isCardFlipped ? 0 : 1)
                .rotation3DEffect(
                    .degrees(isCardFlipped ? 90 : 0),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.4
                )
            
            // 卡正面（後半段顯示，從 -90° 轉入）
            FactionCardFront(faction: faction)
                .opacity(isCardFlipped ? 1 : 0)
                .rotation3DEffect(
                    .degrees(isCardFlipped ? 0 : -90),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.4
                )
        }
        // 位置：初始在牌堆位置，drawn 後到中央
        .offset(y: cardAtCenter ? 0 : Constants.deckOffsetY)
        .scaleEffect(cardAtCenter ? 1.0 : 0.75)
        // 陰影隨抽取加深（卡牌「浮起」效果）
        .shadow(
            color: isCardFlipped
                ? (myFaction?.factionColor ?? Theme.accent).opacity(0.4)
                : Color.black.opacity(cardAtCenter ? 0.3 : 0),
            radius: cardAtCenter ? 20 : 0,
            x: 0,
            y: cardAtCenter ? 10 : 0
        )
        // 揭示時的光暈脈衝
        .overlay(
            RoundedRectangle(cornerRadius: Constants.cardCornerRadius)
                .strokeBorder(
                    (myFaction?.factionColor ?? Theme.accent).opacity(animPhase == .revealed ? 0.6 : 0),
                    lineWidth: 2
                )
                .frame(width: Constants.cardWidth + 8, height: Constants.cardHeight + 8)
                .scaleEffect(animPhase == .revealed ? 1.05 : 1.0)
                .animation(.easeOut(duration: 0.8), value: animPhase)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isCardFlipped
            ? "\(faction.faction.displayName) \(faction.number > 0 ? "編號 \(faction.number)" : "")"
            : "流派卡牌，等待翻轉"
        )
    }
    
    // MARK: - Deck Pile（扇形牌堆）
    
    /// 牌堆視覺 — 扇形展開的卡背，模擬真實牌堆
    private var deckPile: some View {
        ZStack {
            ForEach(0..<Constants.deckCardCount, id: \.self) { index in
                let reverseIndex = Constants.deckCardCount - 1 - index
                let normalizedIndex = Double(reverseIndex) - Double(Constants.deckCardCount - 1) / 2.0
                
                FactionCardBack()
                    .scaleEffect(0.75)
                    .rotationEffect(.degrees(normalizedIndex * Constants.deckFanAngle))
                    .offset(x: CGFloat(normalizedIndex) * Constants.deckFanOffset)
                    .opacity(0.3 + Double(index) * 0.15)
            }
        }
        .offset(y: Constants.deckOffsetY)
        .accessibilityHidden(true)
    }
    
    // MARK: - Confirm Section
    
    @ViewBuilder
    private var confirmSection: some View {
        if isConfirmed {
            HStack(spacing: Spacing.sm) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.success)
                    .font(.title2)
                Text("已確認，等待其他玩家...")
                    .foregroundStyle(Theme.textSecondary)
                    .font(Typography.bodyLarge)
            }
            .padding()
            .transition(.scale.combined(with: .opacity))
        } else {
            NNButton("確認", style: .primary, icon: "hand.thumbsup.fill") {
                confirmFaction()
            }
            .padding(.horizontal, Spacing.xl)
            .disabled(!isCardFlipped)
            .opacity(isCardFlipped ? 1 : 0.5)
        }
    }
    
    // MARK: - Actions
    
    private func loadFaction() async {
        let shuffleDuration = AppConfigStore.shared.factionRevealShuffleDuration
        let deckSettleDuration = AppConfigStore.shared.factionRevealDeckSettleDuration
        let drawToCenterDelay = AppConfigStore.shared.factionRevealDrawToCenterDelay
        let drawnHoldDuration = AppConfigStore.shared.factionRevealDrawnHoldDuration
        let flipDuration = AppConfigStore.shared.factionRevealFlipDuration
        let postRevealDelay = AppConfigStore.shared.factionRevealPostRevealDelay

        isLoadingFaction = true
        loadError = nil
        do {
            myFaction = try await viewModel.getMyFaction()
            isLoadingFaction = false
            
            // ── 階段 0：洗牌動畫（~1.8s） ──
            animPhase = .shuffling
            showingShuffleAnimation = true
            
            // 等待洗牌動畫完成（~1.7s）
            // DeckShuffleView 的 onComplete 會設定 animPhase = .deckReady
            try? await Task.sleep(nanoseconds: secondsToNanoseconds(shuffleDuration))
            
            // 等待牌堆穩定就位
            try? await Task.sleep(nanoseconds: secondsToNanoseconds(deckSettleDuration))
            
            // ── 階段 2：卡牌從牌堆抽出飛向中央（0.7s） ──
            withAnimation(.spring(response: 0.7, dampingFraction: 0.75)) {
                animPhase = .drawing
            }
            // 稍微延遲後移除牌堆
            try? await Task.sleep(nanoseconds: secondsToNanoseconds(drawToCenterDelay))
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                animPhase = .drawn
            }
            
            // ── 階段 3：停頓欣賞卡背（0.6s） ──
            try? await Task.sleep(nanoseconds: secondsToNanoseconds(drawnHoldDuration))
            
            // ── 階段 4：3D 翻轉揭示（0.5s） ──
            // Haptic 提示即將揭示
            let prepGenerator = UIImpactFeedbackGenerator(style: .light)
            prepGenerator.impactOccurred()
            
            withAnimation(.spring(response: flipDuration, dampingFraction: 0.7)) {
                animPhase = .flipping
            }
            try? await Task.sleep(nanoseconds: secondsToNanoseconds(flipDuration))
            
            // ── 階段 5：揭示完成 + 光暈 + UI 出現 ──
            let revealGenerator = UIImpactFeedbackGenerator(style: .medium)
            revealGenerator.impactOccurred()
            
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                animPhase = .revealed
            }
            
            // 延遲後顯示 UI 元素
            try? await Task.sleep(nanoseconds: secondsToNanoseconds(postRevealDelay))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                showUI = true
            }
        } catch {
            isLoadingFaction = false
            loadError = error.localizedDescription
        }
    }

    private func secondsToNanoseconds(_ seconds: TimeInterval) -> UInt64 {
        UInt64(max(seconds, 0.01) * 1_000_000_000)
    }
    
    private func confirmFaction() {
        // Haptic 回饋
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        
        withAnimation(.spring(response: 0.3)) {
            isConfirmed = true
        }
        Task {
            await viewModel.submitFactionConfirmation()
        }
    }
}

// MARK: - Faction Card Back

/// 卡背面 — 翻轉前顯示
private struct FactionCardBack: View {
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Constants.cardCornerRadius)
                .fill(
                    LinearGradient(
                        colors: [
                            Theme.CardVisual.Faction.frameDark,
                            Theme.CardVisual.Faction.frameMid
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            ForEach(0..<6, id: \.self) { index in
                RoundedRectangle(cornerRadius: 3)
                    .fill(Theme.CardVisual.Faction.waveBlue.opacity(0.2))
                    .frame(width: Constants.cardWidth * 0.62, height: 3)
                    .rotationEffect(.degrees(index.isMultiple(of: 2) ? 16 : -16))
                    .offset(y: CGFloat(index - 2) * 20)
            }

            VStack(spacing: Spacing.md) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.92))
                    .frame(width: 66, height: 66)
                    .overlay {
                        Image(systemName: "building.columns.fill")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(Theme.CardVisual.Faction.waveBlue)
                    }

                Text("流派牌")
                    .font(.system(size: 24, weight: .black, design: .serif))
                    .foregroundStyle(Theme.CardVisual.Faction.symbol.opacity(0.95))
            }

            RoundedRectangle(cornerRadius: Constants.cardCornerRadius)
                .stroke(Theme.CardVisual.Faction.waveBlue.opacity(0.76), lineWidth: Constants.cardBorderWidth)
        }
        .frame(width: Constants.cardWidth, height: Constants.cardHeight)
    }

    private enum Constants {
        static let cardCornerRadius: CGFloat = 20
        static let cardBorderWidth: CGFloat = 3
        static let cardWidth: CGFloat = 200
        static let cardHeight: CGFloat = 250
    }
}

// MARK: - Faction Card Front

/// 卡正面 — 翻轉後顯示流派資訊
private struct FactionCardFront: View {
    let faction: PlayerFaction
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Constants.cardCornerRadius)
                .fill(
                    LinearGradient(
                        colors: [
                            Theme.CardVisual.Faction.frameDark,
                            Theme.CardVisual.Faction.frameMid
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            RoundedRectangle(cornerRadius: Constants.cardCornerRadius)
                .strokeBorder(
                    Theme.CardVisual.Faction.edgeAccent.opacity(0.94),
                    lineWidth: Constants.cardBorderWidth
                )

            RoundedRectangle(cornerRadius: Constants.cardCornerRadius - 4, style: .continuous)
                .fill(Color.white)
                .padding(10)

            VStack(spacing: 0) {
                sceneSky
                    .frame(height: Constants.cardHeight * 0.72)
                infoBand
                    .frame(height: Constants.cardHeight * 0.28)
            }
            .padding(10)
        }
        .frame(width: Constants.cardWidth, height: Constants.cardHeight)
    }

    private var sceneSky: some View {
        GeometryReader { geo in
            let palette = factionPalette

            ZStack {
                LinearGradient(
                    colors: palette.sky,
                    startPoint: .top,
                    endPoint: .bottom
                )

                ForEach(0..<2, id: \.self) { layer in
                    FactionRevealMountainShape(amplitude: layer == 0 ? 0.09 : 0.12)
                        .fill(Color.white.opacity(layer == 0 ? 0.35 : 0.22))
                        .frame(height: geo.size.height * (layer == 0 ? 0.26 : 0.22))
                        .offset(y: geo.size.height * (layer == 0 ? -0.08 : -0.02))
                }

                VStack(spacing: 0) {
                    Spacer(minLength: 0)

                    FactionRevealWaveShape()
                        .fill(palette.wave.opacity(0.95))
                        .frame(height: geo.size.height * 0.22)

                    FactionRevealWaveShape()
                        .fill(palette.wave.opacity(0.76))
                        .frame(height: geo.size.height * 0.12)
                }

                temple(geo: geo, waveColor: palette.wave)
            }
            .clipShape(RoundedRectangle(cornerRadius: Constants.cardCornerRadius - 7, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Constants.cardCornerRadius - 7, style: .continuous)
                    .stroke(Color.black.opacity(0.14), lineWidth: 1)
            )
        }
    }

    private var infoBand: some View {
        ZStack {
            FactionRevealInfoShape()
                .fill(Color.white)
                .overlay(
                    FactionRevealInfoShape()
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )

            Text(displayTitleText)
                .font(.system(size: 32, weight: .black, design: .serif))
                .foregroundStyle(displayTitleColor)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.top, 6)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func temple(geo: GeometryProxy, waveColor: Color) -> some View {
        let width = geo.size.width
        let height = geo.size.height

        return ZStack {
            RoundedRectangle(cornerRadius: width * 0.03, style: .continuous)
                .fill(Theme.CardVisual.Faction.templeShadow.opacity(0.9))
                .frame(width: width * 0.42, height: height * 0.45)
                .offset(y: height * 0.11)

            RoundedRectangle(cornerRadius: width * 0.03, style: .continuous)
                .fill(Theme.CardVisual.Faction.templeStone)
                .frame(width: width * 0.42, height: height * 0.44)
                .offset(y: height * 0.095)

            RoundedRectangle(cornerRadius: width * 0.02, style: .continuous)
                .fill(Theme.CardVisual.Faction.templeStone)
                .frame(width: width * 0.58, height: height * 0.08)
                .offset(y: -height * 0.02)

            RoundedRectangle(cornerRadius: width * 0.02, style: .continuous)
                .fill(Theme.CardVisual.Faction.templeStone)
                .frame(width: width * 0.48, height: height * 0.06)
                .offset(y: -height * 0.07)

            Circle()
                .fill(Color.white.opacity(0.9))
                .frame(width: width * 0.17, height: width * 0.17)
                .overlay {
                    factionTopIcon
                        .font(.system(size: width * 0.09, weight: .bold))
                        .foregroundStyle(waveColor.opacity(0.95))
                }
                .offset(y: -height * 0.2)

            Circle()
                .fill(Color.black.opacity(0.36))
                .frame(width: width * 0.18, height: width * 0.18)
                .offset(y: height * 0.12)

            Circle()
                .stroke(Color.white.opacity(0.65), lineWidth: max(1, width * 0.012))
                .frame(width: width * 0.17, height: width * 0.17)
                .offset(y: height * 0.12)

            Text(faction.number > 0 ? "\(faction.number)" : "X")
                .font(.system(size: width * 0.1, weight: .black, design: .rounded))
                .foregroundStyle(Color.white)
                .offset(y: height * 0.12)
        }
    }

    private var factionPalette: FactionCardPalette {
        switch faction.faction {
        case .lotus:
            return FactionCardPalette(
                sky: [Theme.CardVisual.Faction.lotusSkyTop, Theme.CardVisual.Faction.lotusSkyMid, Theme.CardVisual.Faction.lotusSkyBottom],
                wave: Theme.CardVisual.Faction.waveBlue
            )
        case .crane:
            return FactionCardPalette(
                sky: [Theme.CardVisual.Faction.craneSkyTop, Theme.CardVisual.Faction.craneSkyMid, Theme.CardVisual.Faction.craneSkyBottom],
                wave: Theme.CardVisual.Faction.waveRed
            )
        case .ronin:
            return FactionCardPalette(
                sky: [Theme.CardVisual.Faction.roninSkyTop, Theme.CardVisual.Faction.roninSkyMid, Theme.CardVisual.Faction.roninSkyBottom],
                wave: Theme.CardVisual.Faction.wavePurple
            )
        }
    }

    private var titleText: String {
        switch faction.faction {
        case .lotus: return "蓮花"
        case .crane: return "仙鶴"
        case .ronin: return "浪人"
        }
    }

    private var displayTitleText: String {
        switch faction.faction {
        case .ronin:
            return "浪人"
        case .lotus, .crane:
            if faction.number > 0 {
                return "\(titleText) #\(faction.number)"
            }
            return titleText
        }
    }

    private var displayTitleColor: Color {
        switch faction.faction {
        case .lotus:
            return Theme.lotusColor
        case .crane:
            return Theme.craneColor
        case .ronin:
            return Theme.CardVisual.Faction.ink
        }
    }

    @ViewBuilder
    private var factionTopIcon: some View {
        switch faction.faction {
        case .lotus:
            Image(systemName: "leaf.fill")
        case .crane:
            Image(systemName: "bird.fill")
        case .ronin:
            Image(systemName: "xmark")
        }
    }
    
    private enum Constants {
        static let cardWidth: CGFloat = 200
        static let cardHeight: CGFloat = 250
        static let cardCornerRadius: CGFloat = 20
        static let cardBorderWidth: CGFloat = 3
    }
}

private struct FactionCardPalette {
    let sky: [Color]
    let wave: Color
}

private struct FactionRevealMountainShape: Shape {
    let amplitude: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let baseline = rect.height * 0.7

        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: baseline))
        path.addCurve(
            to: CGPoint(x: rect.width * 0.28, y: baseline - rect.height * amplitude),
            control1: CGPoint(x: rect.width * 0.1, y: baseline),
            control2: CGPoint(x: rect.width * 0.18, y: baseline - rect.height * amplitude * 1.1)
        )
        path.addCurve(
            to: CGPoint(x: rect.width * 0.62, y: baseline - rect.height * amplitude * 0.25),
            control1: CGPoint(x: rect.width * 0.38, y: baseline - rect.height * amplitude * 0.9),
            control2: CGPoint(x: rect.width * 0.52, y: baseline)
        )
        path.addCurve(
            to: CGPoint(x: rect.width, y: baseline - rect.height * amplitude * 0.95),
            control1: CGPoint(x: rect.width * 0.74, y: baseline - rect.height * amplitude * 0.4),
            control2: CGPoint(x: rect.width * 0.88, y: baseline - rect.height * amplitude * 1.2)
        )
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct FactionRevealWaveShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = rect.width / 5

        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height * 0.55))

        for index in 0...5 {
            let x = CGFloat(index) * step
            let y = rect.height * (index.isMultiple(of: 2) ? 0.46 : 0.62)
            path.addQuadCurve(
                to: CGPoint(x: min(rect.width, x + step * 0.5), y: y),
                control: CGPoint(x: x + step * 0.25, y: rect.height * (index.isMultiple(of: 2) ? 0.28 : 0.72))
            )
        }

        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct FactionRevealInfoShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let crest = max(6, rect.height * 0.24)

        path.move(to: CGPoint(x: 0, y: crest))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: crest),
            control: CGPoint(x: rect.width * 0.5, y: 0)
        )
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        NNBackground()
        Text("FactionRevealPhaseView Preview")
            .foregroundStyle(Theme.textPrimary)
    }
}
#endif
