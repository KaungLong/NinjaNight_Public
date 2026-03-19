//
//  NinjaCardView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - Selection Style

enum NinjaCardSelectionStyle {
    case prominent
    case subtle
}

// MARK: - NinjaCardView

/// 單張忍者牌卡片元件
/// 支援正反面顯示、選中狀態和翻轉動畫
struct NinjaCardView: View {

    // MARK: - Properties

    let card: NinjaCard
    let isSelected: Bool
    let isFlipped: Bool
    let isDisabled: Bool
    let selectionStyle: NinjaCardSelectionStyle
    let cardWidth: CGFloat
    let cardHeight: CGFloat
    let onTap: (() -> Void)?

    private let cornerRadius: CGFloat = 12

    // MARK: - Initialization

    init(
        card: NinjaCard,
        isSelected: Bool = false,
        isFlipped: Bool = false,
        isDisabled: Bool = false,
        selectionStyle: NinjaCardSelectionStyle = .prominent,
        cardWidth: CGFloat = 100,
        cardHeight: CGFloat = 150,
        onTap: (() -> Void)? = nil
    ) {
        self.card = card
        self.isSelected = isSelected
        self.isFlipped = isFlipped
        self.isDisabled = isDisabled
        self.selectionStyle = selectionStyle
        self.cardWidth = cardWidth
        self.cardHeight = cardHeight
        self.onTap = onTap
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
        .frame(width: cardWidth, height: cardHeight)
        .rotation3DEffect(
            .degrees(isFlipped ? 180 : 0),
            axis: (x: 0, y: 1, z: 0)
        )
        .scaleEffect(isSelected ? selectedScale : 1.0)
        .shadow(
            color: isSelected ? selectedShadowColor : Theme.cardShadow,
            radius: isSelected ? selectedShadowRadius : 5,
            x: 0,
            y: isSelected ? selectedShadowYOffset : 3
        )
        .opacity(isDisabled ? 0.5 : 1.0)
        .animation(Theme.springAnimation, value: isSelected)
        .animation(Theme.flipAnimation, value: isFlipped)
        .onTapGesture {
            if !isDisabled {
                HapticManager.soft()
                onTap?()
            }
        }
        .accessibilityLabel(cardAccessibilityLabel)
        .accessibilityHint(isDisabled ? "此卡牌目前無法選擇" : "點擊選擇此卡牌")
    }

    // MARK: - Card Front

    private var cardFront: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(
                    LinearGradient(
                        colors: [
                            Theme.CardVisual.Ninja.frameDark,
                            Theme.CardVisual.Ninja.frameMid
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            RoundedRectangle(cornerRadius: cornerRadius - 1)
                .stroke(Theme.CardVisual.Ninja.edgeAccent.opacity(0.7), lineWidth: 1.5)

            VStack(spacing: 0) {
                sceneArea
                    .frame(height: cardHeight * 0.7)

                infoPanel
                    .frame(height: cardHeight * 0.3)
            }
            .padding(6)

            if isSelected {
                selectedGlow
            }

            badgeOverlay
        }
    }

    private var sceneArea: some View {
        GeometryReader { geo in
            let sceneRadius: CGFloat = 8

            ZStack {
                LinearGradient(
                    colors: sceneGradient,
                    startPoint: .top,
                    endPoint: .bottom
                )

                Circle()
                    .fill(Theme.CardVisual.Ninja.moonGlow.opacity(card.type.isActiveCard ? 0.82 : 0.75))
                    .frame(width: geo.size.width * 0.28)
                    .offset(x: geo.size.width * 0.26, y: -geo.size.height * 0.34)

                VStack(spacing: 0) {
                    Spacer(minLength: 0)

                    NinjaLandscapeShape(amplitude: 0.16)
                        .fill(Color.black.opacity(0.35))
                        .frame(height: geo.size.height * 0.32)

                    NinjaLandscapeShape(amplitude: 0.12)
                        .fill(Color.black.opacity(0.52))
                        .frame(height: geo.size.height * 0.28)
                }

                ForEach(0..<4, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.black.opacity(0.28))
                        .frame(width: geo.size.width * 0.5, height: 2)
                        .rotationEffect(.degrees(index.isMultiple(of: 2) ? 34 : -34))
                        .offset(
                            x: index.isMultiple(of: 2) ? -geo.size.width * 0.36 : geo.size.width * 0.36,
                            y: geo.size.height * (index < 2 ? -0.12 : 0.16)
                        )
                }

                Image(systemName: ninjaSymbolName)
                    .font(.system(size: geo.size.width * 0.33, weight: .semibold))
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

    private var infoPanel: some View {
        ZStack {
            NinjaInfoPanelShape()
                .fill(Theme.CardVisual.Ninja.paper)
                .overlay(
                    NinjaInfoPanelShape()
                        .stroke(Theme.CardVisual.Ninja.paperShadow.opacity(0.72), lineWidth: 1)
                )

            VStack(spacing: 0) {
                if let cardSecondaryTitle {
                    Text(cardSecondaryTitle)
                        .font(.system(size: 7, weight: .semibold))
                        .foregroundStyle(badgeColor)
                        .lineLimit(1)
                        .padding(.top, 6)
                }

                Spacer(minLength: 0)
                cardPrimaryTitleView
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private var badgeOverlay: some View {
        VStack {
            Spacer(minLength: 0)
            HStack {
                Spacer(minLength: 0)
                if card.type.isActiveCard, card.number > 0 {
                    Circle()
                        .fill(badgeColor)
                        .frame(width: badgeDiameter, height: badgeDiameter)
                        .overlay {
                            Text("\(card.number)")
                                .font(.system(size: badgeNumberFontSize, weight: .black, design: .rounded))
                                .foregroundStyle(Color.white)
                        }
                        .shadow(color: Color.black.opacity(0.25), radius: 2, x: 0, y: 1)
                } else {
                    specialBadge
                }
            }
        }
        .padding(badgePadding)
    }

    private var specialBadge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(badgeColor)
                .frame(width: specialBadgeWidth, height: specialBadgeHeight)

            Image(systemName: specialMarkerSymbol)
                .font(.system(size: specialBadgeFontSize, weight: .bold))
                .foregroundStyle(.white)
        }
        .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
    }

    private var selectedGlow: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(
                RadialGradient(
                    colors: [Color.white.opacity(selectedGlowOpacity), Color.clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: cardWidth * 0.7
                )
            )
    }

    // MARK: - Card Back

    private var cardBack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius)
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
                            Theme.CardVisual.Ninja.moonGlow.opacity(0.8),
                            Theme.CardVisual.Ninja.moonGlow.opacity(0.05)
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: 42
                    )
                )
                .frame(width: 62, height: 62)
                .offset(y: -22)

            ForEach(0..<5, id: \.self) { idx in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Theme.CardVisual.Ninja.numberBadge.opacity(0.24))
                    .frame(width: 74, height: 2)
                    .rotationEffect(.degrees(idx.isMultiple(of: 2) ? 32 : -32))
                    .offset(
                        x: idx.isMultiple(of: 2) ? -26 : 26,
                        y: idx < 3 ? -4 : 26
                    )
            }

            VStack(spacing: 4) {
                Image(systemName: "figure.run.circle.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.CardVisual.Ninja.symbol)

                Text("NINJA")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Theme.CardVisual.Ninja.symbol.opacity(0.95))

                Text("忍者牌")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.CardVisual.Ninja.symbol.opacity(0.88))
            }

            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Theme.CardVisual.Ninja.numberBadge.opacity(0.55), lineWidth: 1.6)
        }
        .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
    }

    // MARK: - Selection Visuals

    private var selectedScale: CGFloat {
        selectionStyle == .prominent ? 1.1 : 1.0
    }

    private var selectedShadowColor: Color {
        selectionGlowColor.opacity(selectionStyle == .prominent ? 0.56 : 0.35)
    }

    private var selectedShadowRadius: CGFloat {
        selectionStyle == .prominent ? 15 : 8
    }

    private var selectedShadowYOffset: CGFloat {
        selectionStyle == .prominent ? 8 : 4
    }

    private var selectedGlowOpacity: Double {
        selectionStyle == .prominent ? 0.3 : 0.18
    }

    // MARK: - Derived Visuals

    private var sceneGradient: [Color] {
        card.type.cardSceneGradient
    }

    private var selectionGlowColor: Color {
        badgeColor
    }

    private var cardPrimaryTitle: String {
        if card.type == .trickster, let effect = card.tricksterEffect {
            return "\(card.type.displayName)\n\(effect.displayName)"
        }
        return card.type.displayName
    }

    @ViewBuilder
    private var cardPrimaryTitleView: some View {
        if card.type == .trickster, let effect = card.tricksterEffect {
            VStack(spacing: 1) {
                Text(card.type.displayName)
                    .font(.system(size: 10, weight: .bold, design: .serif))
                    .foregroundStyle(badgeColor)
                    .lineLimit(1)
                Text(effect.displayName)
                    .font(.system(size: 9, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.CardVisual.Ninja.ink)
                    .lineLimit(1)
            }
            .multilineTextAlignment(.center)
        } else {
            Text(cardPrimaryTitle)
                .font(.system(size: 10, weight: .bold, design: .serif))
                .foregroundStyle(badgeColor)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
    }

    private var cardAccessibilityLabel: String {
        if card.type == .trickster, let effect = card.tricksterEffect {
            return "\(card.type.displayName)，\(effect.displayName)"
        }
        return card.type.displayName
    }

    private var cardSecondaryTitle: String? {
        if card.type.isPassiveCard {
            return "被動"
        }
        if card.type.isCounterCard {
            return "反制"
        }
        return nil
    }

    private var badgeColor: Color {
        card.type.themeColor
    }

    private var badgeDiameter: CGFloat {
        min(28, max(16, cardWidth * 0.24))
    }

    private var badgeNumberFontSize: CGFloat {
        max(9, badgeDiameter * 0.55)
    }

    private var specialBadgeWidth: CGFloat {
        badgeDiameter
    }

    private var specialBadgeHeight: CGFloat {
        badgeDiameter * 0.83
    }

    private var specialBadgeFontSize: CGFloat {
        max(8, badgeDiameter * 0.46)
    }

    private var badgePadding: CGFloat {
        max(5, cardWidth * 0.08)
    }

    private var ninjaSymbolName: String {
        switch card.type {
        case .spy:
            return "eye.fill"
        case .hermit:
            return "house.lodge.fill"
        case .trickster:
            return "theatermasks.fill"
        case .blindAssassin:
            return "figure.fencing"
        case .jonin:
            return "crown.fill"
        case .mastermind:
            return "brain.head.profile"
        case .martyr:
            return "heart.fill"
        case .reflector:
            return "shield.lefthalf.filled"
        }
    }

    private var specialMarkerSymbol: String {
        switch card.type {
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
}

// MARK: - Shapes

private struct NinjaLandscapeShape: Shape {
    let amplitude: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let baseline = rect.height * 0.5

        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: baseline + rect.height * amplitude))

        path.addCurve(
            to: CGPoint(x: rect.width * 0.32, y: baseline - rect.height * amplitude),
            control1: CGPoint(x: rect.width * 0.12, y: baseline + rect.height * amplitude * 0.9),
            control2: CGPoint(x: rect.width * 0.2, y: baseline - rect.height * amplitude * 1.1)
        )

        path.addCurve(
            to: CGPoint(x: rect.width * 0.68, y: baseline + rect.height * amplitude * 0.85),
            control1: CGPoint(x: rect.width * 0.45, y: baseline - rect.height * amplitude * 0.8),
            control2: CGPoint(x: rect.width * 0.56, y: baseline + rect.height * amplitude * 1.1)
        )

        path.addCurve(
            to: CGPoint(x: rect.width, y: baseline - rect.height * amplitude * 0.45),
            control1: CGPoint(x: rect.width * 0.8, y: baseline + rect.height * amplitude * 0.4),
            control2: CGPoint(x: rect.width * 0.92, y: baseline - rect.height * amplitude)
        )

        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct NinjaInfoPanelShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let crestHeight = max(8, rect.height * 0.28)

        path.move(to: CGPoint(x: 0, y: crestHeight))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: crestHeight),
            control: CGPoint(x: rect.width * 0.5, y: 0)
        )
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

// MARK: - NinjaCardType Emoji Extension

extension NinjaCardType {
    /// 卡牌對應的 Emoji 圖示
    var emoji: String {
        switch self {
        case .spy: return "🕵️"
        case .hermit: return "🏚️"
        case .trickster: return "🃏"
        case .blindAssassin: return "🗡️"
        case .jonin: return "👑"
        case .mastermind: return "🧠"
        case .martyr: return GameEmoji.skull
        case .reflector: return "🛡️"
        }
    }
}

// MARK: - Preview

#Preview("Single Card") {
    NinjaCardView(
        card: NinjaCard(type: .spy, number: 1),
        isSelected: false
    )
    .padding()
    .background(Color(hex: "#1A0F2E"))
}

#Preview("Selected Card") {
    NinjaCardView(
        card: NinjaCard(type: .jonin, number: 5),
        isSelected: true
    )
    .padding()
    .background(Color(hex: "#1A0F2E"))
}

#Preview("Trickster Cards") {
    ScrollView(.horizontal) {
        HStack(spacing: 12) {
            ForEach(1...6, id: \.self) { number in
                NinjaCardView(
                    card: NinjaCard(type: .trickster, number: number)
                )
            }
        }
        .padding()
    }
    .background(Color(hex: "#1A0F2E"))
}

#Preview("Special Cards") {
    HStack(spacing: 16) {
        NinjaCardView(card: NinjaCard(type: .mastermind, number: 0))
        NinjaCardView(card: NinjaCard(type: .martyr, number: 0))
        NinjaCardView(card: NinjaCard(type: .reflector, number: 0))
    }
    .padding()
    .background(Color(hex: "#1A0F2E"))
}

#Preview("Card Back") {
    NinjaCardView(
        card: NinjaCard(type: .spy, number: 1),
        isFlipped: true
    )
    .padding()
    .background(Color(hex: "#1A0F2E"))
}

#Preview("All Card Types") {
    ScrollView(.horizontal) {
        HStack(spacing: 12) {
            ForEach(NinjaCardType.allCases, id: \.self) { type in
                NinjaCardView(
                    card: NinjaCard(type: type, number: type.isActiveCard ? 1 : 0)
                )
            }
        }
        .padding()
    }
    .background(Color(hex: "#1A0F2E"))
}

#Preview("Disabled Card") {
    HStack(spacing: 16) {
        NinjaCardView(
            card: NinjaCard(type: .spy, number: 1),
            isDisabled: false
        )
        NinjaCardView(
            card: NinjaCard(type: .spy, number: 2),
            isDisabled: true
        )
    }
    .padding()
    .background(Color(hex: "#1A0F2E"))
}
