//
//  RevealedCardView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import SwiftUI

// MARK: - RevealedCardView

/// 揭示卡牌顯示元件
/// 用於顯示被揭示的流派牌或忍者牌，帶有翻牌動畫
struct RevealedCardView: View {

    // MARK: - Properties

    let factionCard: FactionCard?
    let ninjaCard: NinjaCard?
    let showFlipAnimation: Bool
    let size: CardSize

    // MARK: - State

    @State private var isFlipped = false
    @State private var showGlow = false
    @State private var animationTask: Task<Void, Never>?

    // MARK: - Animation Timing Constants

    private enum AnimationTiming {
        static let flipDelay: Duration = .milliseconds(300)
        static let glowStartDelay: Duration = .milliseconds(600)
        static let glowDuration: Duration = .milliseconds(800)
    }

    // MARK: - Card Size

    enum CardSize {
        case small
        case medium
        case large

        var dimensions: CGSize {
            switch self {
            case .small: return CGSize(width: 80, height: 120)
            case .medium: return CGSize(width: 120, height: 180)
            case .large: return CGSize(width: 160, height: 240)
            }
        }

        var cornerRadius: CGFloat {
            switch self {
            case .small: return 8
            case .medium: return 12
            case .large: return 16
            }
        }

        var iconSize: CGFloat {
            switch self {
            case .small: return 24
            case .medium: return 40
            case .large: return 56
            }
        }

        var titleFont: Font {
            switch self {
            case .small: return Typography.captionMedium
            case .medium: return Typography.bodyLarge
            case .large: return Typography.headlineSmall
            }
        }

        var numberFont: Font {
            switch self {
            case .small: return Typography.headlineSmall
            case .medium: return Typography.headlineMedium
            case .large: return Typography.headlineLarge
            }
        }
    }

    // MARK: - Initialization

    init(
        factionCard: FactionCard? = nil,
        ninjaCard: NinjaCard? = nil,
        showFlipAnimation: Bool = true,
        size: CardSize = .medium
    ) {
        self.factionCard = factionCard
        self.ninjaCard = ninjaCard
        self.showFlipAnimation = showFlipAnimation
        self.size = size
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            if isFlipped {
                cardBack
            } else {
                cardFront
            }
        }
        .frame(width: size.dimensions.width, height: size.dimensions.height)
        .rotation3DEffect(
            .degrees(isFlipped ? 180 : 0),
            axis: (x: 0, y: 1, z: 0)
        )
        .shadow(
            color: glowColor.opacity(showGlow ? 0.56 : 0.28),
            radius: showGlow ? 18 : 8,
            x: 0,
            y: showGlow ? 0 : 4
        )
        .animation(Theme.flipAnimation, value: isFlipped)
        .onAppear {
            resetRevealState(shouldAnimate: showFlipAnimation)
        }
        .onChange(of: showFlipAnimation) { _, shouldAnimate in
            resetRevealState(shouldAnimate: shouldAnimate)
        }
        .onDisappear {
            animationTask?.cancel()
            animationTask = nil
        }
    }

    // MARK: - Animation

    private func startFlipAnimation() {
        animationTask = Task { @MainActor in
            try? await Task.sleep(for: AnimationTiming.flipDelay)
            guard !Task.isCancelled else { return }

            withAnimation(Theme.flipAnimation) {
                isFlipped = false
            }

            try? await Task.sleep(for: AnimationTiming.glowStartDelay)
            guard !Task.isCancelled else { return }

            withAnimation(.easeInOut(duration: 0.5)) {
                showGlow = true
            }

            try? await Task.sleep(for: AnimationTiming.glowDuration)
            guard !Task.isCancelled else { return }

            withAnimation(.easeInOut(duration: 0.5)) {
                showGlow = false
            }
        }
    }

    private func resetRevealState(shouldAnimate: Bool) {
        animationTask?.cancel()
        animationTask = nil
        showGlow = false

        if shouldAnimate {
            isFlipped = true
            startFlipAnimation()
        } else {
            isFlipped = false
        }
    }

    // MARK: - Computed Properties

    private var glowColor: Color {
        if let faction = factionCard?.faction {
            return Theme.color(for: faction)
        }
        if let ninja = ninjaCard {
            return ninja.type.themeColor
        }
        return Theme.accent
    }

    private var insetPadding: CGFloat {
        size.dimensions.width * 0.05
    }

    // MARK: - Card Front

    @ViewBuilder
    private var cardFront: some View {
        if let factionCard {
            factionCardFront(factionCard)
        } else if let ninjaCard {
            ninjaCardFront(ninjaCard)
        } else {
            emptyCard
        }
    }

    private func ninjaCardFront(_ card: NinjaCard) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: size.cornerRadius)
                .fill(
                    LinearGradient(
                        colors: [Theme.CardVisual.Ninja.frameDark, Theme.CardVisual.Ninja.frameMid],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            RoundedRectangle(cornerRadius: size.cornerRadius)
                .stroke(Theme.CardVisual.Ninja.edgeAccent.opacity(0.68), lineWidth: max(1.2, size.dimensions.width * 0.015))

            VStack(spacing: 0) {
                ninjaScene(card)
                    .frame(height: size.dimensions.height * 0.69)

                ninjaInfoPanel(card)
                    .frame(height: size.dimensions.height * 0.31)
            }
            .padding(insetPadding)

            ninjaBadge(card)

            if showGlow {
                RoundedRectangle(cornerRadius: size.cornerRadius)
                    .fill(glowColor.opacity(0.24))
                    .blur(radius: 10)
            }
        }
    }

    private func ninjaScene(_ card: NinjaCard) -> some View {
        GeometryReader { geo in
            let sceneRadius = max(6, size.cornerRadius - 3)

            ZStack {
                LinearGradient(
                    colors: ninjaSceneGradient(for: card),
                    startPoint: .top,
                    endPoint: .bottom
                )

                Circle()
                    .fill(Theme.CardVisual.Ninja.moonGlow.opacity(0.82))
                    .frame(width: geo.size.width * 0.28)
                    .offset(x: geo.size.width * 0.25, y: -geo.size.height * 0.32)

                VStack(spacing: 0) {
                    Spacer(minLength: 0)

                    RevealLandscapeShape(amplitude: 0.16)
                        .fill(Color.black.opacity(0.34))
                        .frame(height: geo.size.height * 0.32)

                    RevealLandscapeShape(amplitude: 0.11)
                        .fill(Color.black.opacity(0.5))
                        .frame(height: geo.size.height * 0.27)
                }

                ForEach(0..<4, id: \.self) { idx in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.black.opacity(0.28))
                        .frame(width: geo.size.width * 0.48, height: max(1, geo.size.height * 0.012))
                        .rotationEffect(.degrees(idx.isMultiple(of: 2) ? 34 : -34))
                        .offset(
                            x: idx.isMultiple(of: 2) ? -geo.size.width * 0.35 : geo.size.width * 0.35,
                            y: geo.size.height * (idx < 2 ? -0.12 : 0.15)
                        )
                }

                ninjaIcon(card.type)
                    .font(.system(size: geo.size.width * 0.3, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.74))
                    .offset(y: geo.size.height * 0.02)
            }
            .clipShape(RoundedRectangle(cornerRadius: sceneRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: sceneRadius, style: .continuous)
                    .stroke(Color.black.opacity(0.24), lineWidth: 1)
            )
        }
    }

    private func ninjaInfoPanel(_ card: NinjaCard) -> some View {
        ZStack {
            RevealNinjaInfoShape()
                .fill(Theme.CardVisual.Ninja.paper)
                .overlay(
                    RevealNinjaInfoShape()
                        .stroke(Theme.CardVisual.Ninja.paperShadow.opacity(0.72), lineWidth: 1)
                )

            VStack(spacing: 0) {
                if let subtitle = ninjaSecondaryTitle(for: card) {
                    Text(subtitle)
                        .font(.system(size: max(6, size.iconSize * 0.14), weight: .semibold))
                        .foregroundStyle(ninjaBadgeColor(for: card))
                        .lineLimit(1)
                        .padding(.top, size.dimensions.height * 0.03)
                }

                Spacer(minLength: 0)
                ninjaPrimaryTitleView(for: card)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, size.dimensions.width * 0.075)
            .padding(.bottom, size.dimensions.height * 0.015)
        }
        .clipShape(RoundedRectangle(cornerRadius: max(5, size.cornerRadius * 0.52), style: .continuous))
    }

    private func ninjaBadge(_ card: NinjaCard) -> some View {
        VStack {
            Spacer(minLength: 0)
            HStack {
                Spacer(minLength: 0)
                if card.type.isActiveCard, card.number > 0 {
                    Circle()
                        .fill(ninjaBadgeColor(for: card))
                        .frame(width: size.dimensions.width * 0.2)
                        .overlay {
                            Text("\(card.number)")
                                .font(.system(size: max(9, size.iconSize * 0.36), weight: .black, design: .rounded))
                                .foregroundStyle(Color.white)
                        }
                } else {
                    RoundedRectangle(cornerRadius: size.dimensions.width * 0.04, style: .continuous)
                        .fill(ninjaBadgeColor(for: card))
                        .frame(width: size.dimensions.width * 0.2, height: size.dimensions.height * 0.11)
                        .overlay {
                            Image(systemName: specialMarkerSymbol(for: card.type))
                                .font(.system(size: max(8, size.iconSize * 0.3), weight: .bold))
                                .foregroundStyle(Color.white)
                        }
                }
            }
        }
        .padding(size.dimensions.width * 0.07)
    }

    private func factionCardFront(_ card: FactionCard) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: size.cornerRadius)
                .fill(
                    LinearGradient(
                        colors: [Theme.CardVisual.Faction.frameDark, Theme.CardVisual.Faction.frameMid],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            RoundedRectangle(cornerRadius: size.cornerRadius)
                .stroke(Theme.CardVisual.Faction.edgeAccent.opacity(0.94), lineWidth: max(1.2, size.dimensions.width * 0.015))

            RoundedRectangle(cornerRadius: max(5, size.cornerRadius - insetPadding * 0.45), style: .continuous)
                .fill(Color.white)
                .padding(insetPadding)

            VStack(spacing: 0) {
                factionSky(card)
                    .frame(height: size.dimensions.height * 0.72)

                factionInfoPanel(card)
                    .frame(height: size.dimensions.height * 0.28)
            }
            .padding(insetPadding)

            if showGlow {
                RoundedRectangle(cornerRadius: size.cornerRadius)
                    .fill(glowColor.opacity(0.25))
                    .blur(radius: 10)
            }
        }
    }

    private func factionSky(_ card: FactionCard) -> some View {
        GeometryReader { geo in
            let skyRadius = max(6, size.cornerRadius - 3)
            let palette = factionPalette(for: card.faction)

            ZStack {
                LinearGradient(
                    colors: palette.sky,
                    startPoint: .top,
                    endPoint: .bottom
                )

                ForEach(0..<2, id: \.self) { layer in
                    RevealMountainShape(amplitude: layer == 0 ? 0.09 : 0.12)
                        .fill(Color.white.opacity(layer == 0 ? 0.35 : 0.22))
                        .frame(height: geo.size.height * (layer == 0 ? 0.26 : 0.22))
                        .offset(y: geo.size.height * (layer == 0 ? -0.08 : -0.02))
                }

                VStack(spacing: 0) {
                    Spacer(minLength: 0)

                    RevealWaveShape()
                        .fill(palette.wave.opacity(0.96))
                        .frame(height: geo.size.height * 0.22)

                    RevealWaveShape()
                        .fill(palette.wave.opacity(0.76))
                        .frame(height: geo.size.height * 0.12)
                }

                factionTemple(card, geo: geo, palette: palette)
            }
            .clipShape(RoundedRectangle(cornerRadius: skyRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: skyRadius, style: .continuous)
                    .stroke(Color.black.opacity(0.15), lineWidth: 1)
            )
        }
    }

    private func factionTemple(_ card: FactionCard, geo: GeometryProxy, palette: FactionPalette) -> some View {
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
                    factionIcon(card.faction)
                        .font(.system(size: width * 0.09, weight: .bold))
                        .foregroundStyle(palette.wave.opacity(0.95))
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

            Text(card.number > 0 ? "\(card.number)" : "X")
                .font(.system(size: width * 0.1, weight: .black, design: .rounded))
                .foregroundStyle(Color.white)
                .offset(y: height * 0.12)
        }
    }

    private func factionInfoPanel(_ card: FactionCard) -> some View {
        ZStack {
            RevealFactionInfoShape()
                .fill(Color.white)
                .overlay(
                    RevealFactionInfoShape()
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )

            Text(factionDisplayTitle(for: card))
                .font(.system(size: max(10, size.iconSize * 0.32), weight: .black, design: .serif))
                .foregroundStyle(factionDisplayColor(for: card.faction))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.horizontal, size.dimensions.width * 0.08)
                .padding(.top, size.dimensions.height * 0.01)
        }
        .clipShape(RoundedRectangle(cornerRadius: max(5, size.cornerRadius * 0.52), style: .continuous))
    }

    // MARK: - Card Back

    private var cardBack: some View {
        Group {
            if let factionCard {
                factionCardBack(for: factionCard)
            } else {
                ninjaCardBack
            }
        }
        .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
    }

    private func factionCardBack(for card: FactionCard) -> some View {
        let palette = factionPalette(for: card.faction)

        return ZStack {
            RoundedRectangle(cornerRadius: size.cornerRadius)
                .fill(
                    LinearGradient(
                        colors: [Theme.CardVisual.Faction.frameDark, Theme.CardVisual.Faction.frameMid],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            ForEach(0..<5, id: \.self) { index in
                RoundedRectangle(cornerRadius: 3)
                    .fill(palette.wave.opacity(0.22))
                    .frame(width: size.dimensions.width * 0.62, height: max(2, size.dimensions.height * 0.013))
                    .rotationEffect(.degrees(index.isMultiple(of: 2) ? 18 : -18))
                    .offset(y: CGFloat(index - 2) * size.dimensions.height * 0.1)
            }

            VStack(spacing: size.dimensions.height * 0.03) {
                RoundedRectangle(cornerRadius: size.dimensions.width * 0.04, style: .continuous)
                    .fill(Color.white.opacity(0.9))
                    .frame(width: size.dimensions.width * 0.32, height: size.dimensions.height * 0.2)
                    .overlay {
                        factionIcon(card.faction)
                            .font(.system(size: size.iconSize * 0.64, weight: .semibold))
                            .foregroundStyle(palette.wave)
                    }

                Text("流派牌")
                    .font(.system(size: max(10, size.iconSize * 0.32), weight: .bold, design: .serif))
                    .foregroundStyle(Theme.CardVisual.Faction.symbol)
            }

            RoundedRectangle(cornerRadius: size.cornerRadius)
                .stroke(palette.wave.opacity(0.76), lineWidth: max(1.2, size.dimensions.width * 0.015))
        }
    }

    private var ninjaCardBack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size.cornerRadius)
                .fill(
                    LinearGradient(
                        colors: [
                            Theme.CardVisual.Ninja.frameDark,
                            Theme.CardVisual.Ninja.frameMid,
                            Color(hex: "#241317")
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Theme.CardVisual.Ninja.moonGlow.opacity(0.82),
                            Theme.CardVisual.Ninja.moonGlow.opacity(0.06)
                        ],
                        center: .center,
                        startRadius: 1,
                        endRadius: size.dimensions.width * 0.34
                    )
                )
                .frame(width: size.dimensions.width * 0.38)
                .offset(y: -size.dimensions.height * 0.12)

            ForEach(0..<5, id: \.self) { idx in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Theme.CardVisual.Ninja.numberBadge.opacity(0.25))
                    .frame(width: size.dimensions.width * 0.62, height: max(2, size.dimensions.height * 0.013))
                    .rotationEffect(.degrees(idx.isMultiple(of: 2) ? 30 : -30))
                    .offset(
                        x: idx.isMultiple(of: 2) ? -size.dimensions.width * 0.2 : size.dimensions.width * 0.2,
                        y: size.dimensions.height * (idx < 3 ? -0.02 : 0.18)
                    )
            }

            VStack(spacing: size.dimensions.height * 0.025) {
                Image(systemName: "figure.run.circle.fill")
                    .font(.system(size: size.iconSize * 0.9, weight: .bold))
                    .foregroundStyle(Theme.CardVisual.Ninja.symbol)

                Text("忍者牌")
                    .font(.system(size: max(10, size.iconSize * 0.32), weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.CardVisual.Ninja.symbol.opacity(0.92))
            }

            RoundedRectangle(cornerRadius: size.cornerRadius)
                .stroke(Theme.CardVisual.Ninja.numberBadge.opacity(0.7), lineWidth: max(1.2, size.dimensions.width * 0.015))
        }
    }

    private var emptyCard: some View {
        RoundedRectangle(cornerRadius: size.cornerRadius)
            .fill(Color.gray.opacity(0.3))
            .overlay(
                RoundedRectangle(cornerRadius: size.cornerRadius)
                    .stroke(Color.gray.opacity(0.5), lineWidth: 2)
            )
    }

    // MARK: - Visual Data

    private func ninjaSceneGradient(for card: NinjaCard) -> [Color] {
        card.type.cardSceneGradient
    }

    private func ninjaPrimaryTitle(for card: NinjaCard) -> String {
        if card.type == .trickster, let effect = card.tricksterEffect {
            return "\(card.type.displayName)\n\(effect.displayName)"
        }
        return card.type.displayName
    }

    @ViewBuilder
    private func ninjaPrimaryTitleView(for card: NinjaCard) -> some View {
        if card.type == .trickster, let effect = card.tricksterEffect {
            VStack(spacing: max(1, size.dimensions.height * 0.004)) {
                Text(card.type.displayName)
                    .font(.system(size: max(8, size.iconSize * 0.24), weight: .bold, design: .serif))
                    .foregroundStyle(ninjaBadgeColor(for: card))
                    .lineLimit(1)
                Text(effect.displayName)
                    .font(.system(size: max(7, size.iconSize * 0.21), weight: .bold, design: .serif))
                    .foregroundStyle(Theme.CardVisual.Ninja.ink)
                    .lineLimit(1)
            }
            .multilineTextAlignment(.center)
        } else {
            Text(ninjaPrimaryTitle(for: card))
                .font(.system(size: max(8, size.iconSize * 0.24), weight: .bold, design: .serif))
                .foregroundStyle(ninjaBadgeColor(for: card))
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
    }

    private func ninjaSecondaryTitle(for card: NinjaCard) -> String? {
        if card.type.isPassiveCard {
            return "被動"
        }
        if card.type.isCounterCard {
            return "反制"
        }
        return nil
    }

    private func ninjaBadgeColor(for card: NinjaCard) -> Color {
        card.type.themeColor
    }

    private func specialMarkerSymbol(for type: NinjaCardType) -> String {
        switch type {
        case .mastermind:
            return "eye.fill"
        case .martyr:
            return "exclamationmark.triangle.fill"
        case .reflector:
            return "shield.fill"
        default:
            return "sparkles"
        }
    }

    private struct FactionPalette {
        let sky: [Color]
        let wave: Color
    }

    private func factionPalette(for faction: Faction) -> FactionPalette {
        switch faction {
        case .lotus:
            return FactionPalette(
                sky: [Theme.CardVisual.Faction.lotusSkyTop, Theme.CardVisual.Faction.lotusSkyMid, Theme.CardVisual.Faction.lotusSkyBottom],
                wave: Theme.CardVisual.Faction.waveBlue
            )
        case .crane:
            return FactionPalette(
                sky: [Theme.CardVisual.Faction.craneSkyTop, Theme.CardVisual.Faction.craneSkyMid, Theme.CardVisual.Faction.craneSkyBottom],
                wave: Theme.CardVisual.Faction.waveRed
            )
        case .ronin:
            return FactionPalette(
                sky: [Theme.CardVisual.Faction.roninSkyTop, Theme.CardVisual.Faction.roninSkyMid, Theme.CardVisual.Faction.roninSkyBottom],
                wave: Theme.CardVisual.Faction.wavePurple
            )
        }
    }

    private func factionTitle(for faction: Faction) -> String {
        switch faction {
        case .lotus: return "蓮花"
        case .crane: return "仙鶴"
        case .ronin: return "浪人"
        }
    }

    private func factionDisplayTitle(for card: FactionCard) -> String {
        switch card.faction {
        case .ronin:
            return "浪人"
        case .lotus, .crane:
            if card.number > 0 {
                return "\(factionTitle(for: card.faction)) #\(card.number)"
            }
            return factionTitle(for: card.faction)
        }
    }

    private func factionDisplayColor(for faction: Faction) -> Color {
        switch faction {
        case .lotus:
            return Theme.lotusColor
        case .crane:
            return Theme.craneColor
        case .ronin:
            return Theme.CardVisual.Faction.ink
        }
    }

    // MARK: - Icons

    @ViewBuilder
    private func factionIcon(_ faction: Faction) -> some View {
        switch faction {
        case .lotus:
            Image(systemName: "leaf.fill")
        case .crane:
            Image(systemName: "bird.fill")
        case .ronin:
            Image(systemName: "xmark")
        }
    }

    @ViewBuilder
    private func ninjaIcon(_ type: NinjaCardType) -> some View {
        switch type {
        case .spy:
            Image(systemName: "eye.fill")
        case .hermit:
            Image(systemName: "house.lodge.fill")
        case .trickster:
            Image(systemName: "theatermasks.fill")
        case .blindAssassin:
            Image(systemName: "figure.fencing")
        case .jonin:
            Image(systemName: "crown.fill")
        case .mastermind:
            Image(systemName: "brain.head.profile")
        case .martyr:
            Image(systemName: "heart.fill")
        case .reflector:
            Image(systemName: "shield.lefthalf.filled")
        }
    }
}

// MARK: - Shapes

private struct RevealLandscapeShape: Shape {
    let amplitude: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let baseline = rect.height * 0.52

        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: baseline + rect.height * amplitude))

        path.addCurve(
            to: CGPoint(x: rect.width * 0.34, y: baseline - rect.height * amplitude),
            control1: CGPoint(x: rect.width * 0.14, y: baseline + rect.height * amplitude),
            control2: CGPoint(x: rect.width * 0.24, y: baseline - rect.height * amplitude)
        )

        path.addCurve(
            to: CGPoint(x: rect.width * 0.7, y: baseline + rect.height * amplitude * 0.8),
            control1: CGPoint(x: rect.width * 0.48, y: baseline - rect.height * amplitude * 0.7),
            control2: CGPoint(x: rect.width * 0.58, y: baseline + rect.height * amplitude)
        )

        path.addCurve(
            to: CGPoint(x: rect.width, y: baseline - rect.height * amplitude * 0.45),
            control1: CGPoint(x: rect.width * 0.82, y: baseline + rect.height * amplitude * 0.4),
            control2: CGPoint(x: rect.width * 0.92, y: baseline - rect.height * amplitude)
        )

        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct RevealMountainShape: Shape {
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

private struct RevealWaveShape: Shape {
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

private struct RevealNinjaInfoShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let crest = max(7, rect.height * 0.28)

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

private struct RevealFactionInfoShape: Shape {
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
#Preview("Faction Card - Lotus") {
    RevealedCardView(
        factionCard: FactionCard(faction: .lotus, number: 2),
        showFlipAnimation: true,
        size: .large
    )
    .padding()
    .background(Color.black)
}

#Preview("Faction Card - Crane") {
    RevealedCardView(
        factionCard: FactionCard(faction: .crane, number: 3),
        showFlipAnimation: false,
        size: .medium
    )
    .padding()
    .background(Color.black)
}

#Preview("Faction Card - Ronin") {
    RevealedCardView(
        factionCard: FactionCard(faction: .ronin, number: 0),
        showFlipAnimation: true,
        size: .medium
    )
    .padding()
    .background(Color.black)
}

#Preview("Ninja Card") {
    RevealedCardView(
        ninjaCard: NinjaCard(type: .jonin, number: 10),
        showFlipAnimation: true,
        size: .medium
    )
    .padding()
    .background(Color.black)
}

#Preview("All Sizes") {
    HStack(spacing: 20) {
        RevealedCardView(
            factionCard: FactionCard(faction: .lotus, number: 1),
            showFlipAnimation: false,
            size: .small
        )
        RevealedCardView(
            factionCard: FactionCard(faction: .crane, number: 2),
            showFlipAnimation: false,
            size: .medium
        )
        RevealedCardView(
            factionCard: FactionCard(faction: .ronin, number: 0),
            showFlipAnimation: false,
            size: .large
        )
    }
    .padding()
    .background(Color.black)
}
#endif
