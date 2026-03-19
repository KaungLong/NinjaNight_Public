//
//  GameTableView.swift
//  NinjaNight
//
//  遊戲桌 UI — 橢圓桌 × 緊湊座位卡（方案 A）
//  支援 4–11 人，固定卡片尺寸確保不重疊
//

import SwiftUI

// MARK: - GameTableView

/// 遊戲桌視圖
/// 橢圓桌面 + 沿橢圓周圍分布的座位卡，顯示所有玩家狀態
struct GameTableView: View {

    // MARK: - Properties

    let players: [Player]
    let currentPlayerId: String
    let playerHandCounts: [String: Int]
    let showFactions: Bool
    let currentActorId: String?
    let targetedPlayerId: String?
    let revealedFactionPlayerIds: Set<String>
    let playerHonorTokens: [String: Int]
    let shapeshifterTargetedPlayerIds: Set<String>

    // MARK: - Initializer

    init(
        players: [Player],
        currentPlayerId: String,
        playerHandCounts: [String: Int],
        showFactions: Bool,
        currentActorId: String? = nil,
        targetedPlayerId: String? = nil,
        revealedFactionPlayerIds: Set<String> = [],
        playerHonorTokens: [String: Int] = [:],
        shapeshifterTargetedPlayerIds: Set<String> = []
    ) {
        self.players = players
        self.currentPlayerId = currentPlayerId
        self.playerHandCounts = playerHandCounts
        self.showFactions = showFactions
        self.currentActorId = currentActorId
        self.targetedPlayerId = targetedPlayerId
        self.revealedFactionPlayerIds = revealedFactionPlayerIds
        self.playerHonorTokens = playerHonorTokens
        self.shapeshifterTargetedPlayerIds = shapeshifterTargetedPlayerIds
    }

    // MARK: - Body

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height) - 40

            ZStack {
                tableBackground(size: size)

                ForEach(Array(players.enumerated()), id: \.element.id) { index, player in
                    seatCard(player: player, index: index, total: players.count, size: size)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: - Table Background（橢圓桌面）

    private func tableBackground(size: CGFloat) -> some View {
        let w = size * 0.72
        let h = size * 0.52

        return ZStack {
            // 主體漸層
            Ellipse()
                .fill(
                    LinearGradient(
                        colors: [
                            Theme.backgroundTertiary,
                            Theme.backgroundSecondary,
                            Theme.backgroundPrimary
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // 月光徑向光暈
            RadialGradient(
                colors: [
                    Theme.accent.opacity(0.07),
                    Theme.craneColor.opacity(0.04),
                    Color.clear
                ],
                center: .center,
                startRadius: 0,
                endRadius: w * 0.38
            )
            .clipShape(Ellipse())

            // 中心符文
            ZStack {
                Ellipse()
                    .stroke(Theme.accent.opacity(0.10), lineWidth: 0.5)
                    .frame(width: w * 0.34, height: h * 0.46)

                Circle()
                    .stroke(Theme.craneColor.opacity(0.08), lineWidth: 0.5)
                    .frame(width: min(w, h) * 0.22)

                Text("忍")
                    .font(.system(size: min(w, h) * 0.14, weight: .ultraLight))
                    .foregroundStyle(Theme.accent.opacity(0.16))
            }

            // 四角光點
            ForEach(0..<4, id: \.self) { i in
                let angle = Double(i) * .pi / 2 + .pi / 4
                Circle()
                    .fill(Theme.accent.opacity(0.18))
                    .frame(width: 3.5, height: 3.5)
                    .offset(
                        x: CGFloat(cos(angle)) * w * 0.28,
                        y: CGFloat(sin(angle)) * h * 0.28
                    )
            }
        }
        .frame(width: w, height: h)
        .overlay(
            Ellipse()
                .stroke(
                    LinearGradient(
                        colors: [
                            Theme.accent.opacity(0.35),
                            Theme.craneColor.opacity(0.20),
                            Theme.accent.opacity(0.10)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
        .shadow(color: Theme.craneColor.opacity(0.12), radius: 18, x: 0, y: 0)
        .shadow(color: .black.opacity(0.45), radius: 22, x: 0, y: 10)
    }

    // MARK: - Seat Card 定位

    private func seatCard(player: Player, index: Int, total: Int, size: CGFloat) -> some View {
        let angle = angleForPlayer(index: index, total: total)
        let pos = positionOnEllipse(angle: angle, size: size)

        let isCurrentActor = currentActorId == player.id
        let isTargeted = targetedPlayerId == player.id
        let shouldShowFaction = showFactions || revealedFactionPlayerIds.contains(player.id)
        let honorCount = playerHonorTokens[player.id] ?? 0
        let handCount = playerHandCounts[player.id] ?? 0
        let isShapeshifterTarget = shapeshifterTargetedPlayerIds.contains(player.id)

        // 響應式卡片尺寸：隨 size 縮放，最小 48pt，最大 72pt
        let cardW = min(max(size * 0.175, 48), 72)
        let cardH = cardW * (78.0 / 56.0)

        return SeatCardView(
            player: player,
            isCurrentUser: player.id == currentPlayerId,
            isCurrentActor: isCurrentActor,
            isTargeted: isTargeted,
            isShapeshifterTarget: isShapeshifterTarget,
            showFaction: shouldShowFaction,
            honorCount: honorCount,
            handCount: handCount,
            cardW: cardW,
            cardH: cardH
        )
        .offset(x: pos.x, y: pos.y)
    }

    // MARK: - 幾何計算

    private func angleForPlayer(index: Int, total: Int) -> Double {
        let startAngle = -Double.pi / 2
        let step = (2 * Double.pi) / Double(total)
        return startAngle + step * Double(index)
    }

    /// 沿橢圓周圍取座標（a:b ≈ 4:3，比圓形水平更寬）
    private func positionOnEllipse(angle: Double, size: CGFloat) -> CGPoint {
        let a = size * 0.40   // 水平半軸
        let b = size * 0.30   // 垂直半軸
        return CGPoint(
            x: CGFloat(cos(angle)) * a,
            y: CGFloat(sin(angle)) * b
        )
    }
}

// MARK: - SeatCardView

/// 緊湊座位卡：所有資訊內嵌，固定尺寸，不佔卡外空間
private struct SeatCardView: View {

    let player: Player
    let isCurrentUser: Bool
    let isCurrentActor: Bool
    let isTargeted: Bool
    let isShapeshifterTarget: Bool
    let showFaction: Bool
    let honorCount: Int
    let handCount: Int
    let cardW: CGFloat
    let cardH: CGFloat

    @State private var isPulsing = false

    // 字體大小跟隨卡片寬度縮放
    private var nameFontSize: CGFloat { max(cardW * 0.148, 7) }
    private var smallFontSize: CGFloat { max(cardW * 0.125, 6) }
    private var statusDotSize: CGFloat { max(cardW * 0.155, 8) }

    var body: some View {
        ZStack {
            // ── 卡片主體 ──
            VStack(spacing: 0) {
                factionStrip
                avatarArea   // maxHeight: .infinity，填滿 infoBar 以上所有空間
                infoBar
            }
            .frame(width: cardW, height: cardH)
            .background(cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay(cardBorderOverlay)

            // ── 角落徽章（不受 clip 影響）──
            cornerBadges
        }
        // 行動者脈動光暈（卡片外層）
        .background(
            RoundedRectangle(cornerRadius: 11)
                .stroke(Color.yellow.opacity(isPulsing ? 0.0 : 0.55), lineWidth: 2.5)
                .scaleEffect(isPulsing ? 1.18 : 1.0)
                .animation(
                    isCurrentActor
                        ? .easeOut(duration: 1.1).repeatForever(autoreverses: false)
                        : .default,
                    value: isPulsing
                )
                .opacity(isCurrentActor ? 1 : 0)
        )
        .saturation(player.isAlive ? 1.0 : 0.0)
        .opacity(player.isAlive ? 1.0 : 0.42)
        .onAppear { if isCurrentActor { isPulsing = true } }
        .onChange(of: isCurrentActor) { _, v in isPulsing = v }
    }

    // MARK: - 子元件

    /// 頂部流派標示（揭露時顯示陣營 emoji + 等級編號）
    @ViewBuilder
    private var factionStrip: some View {
        if showFaction, let fc = player.factionCard {
            HStack(spacing: 2) {
                Text(fc.faction.emoji)
                    .font(.system(size: max(cardW * 0.16, 8)))
                if fc.faction != .ronin {
                    Text("#\(fc.number)")
                        .font(.system(size: max(cardW * 0.13, 6.5), weight: .heavy).monospacedDigit())
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: max(cardW * 0.28, 14))
            .background(
                LinearGradient(
                    colors: [
                        Theme.color(for: fc.faction).opacity(0.85),
                        Theme.color(for: fc.faction).opacity(0.55)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        } else {
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(height: 3)
        }
    }

    /// 頭像區域 — 圓角矩形，填滿卡片 infoBar 以上的所有高度
    private var avatarArea: some View {
        ZStack {
            // 底色（圓角矩形，與卡片同寬）
            RoundedRectangle(cornerRadius: cardW * 0.12)
                .fill(avatarBackground)

            // 邊框
            RoundedRectangle(cornerRadius: cardW * 0.12)
                .stroke(avatarBorderColor, lineWidth: isCurrentActor || isCurrentUser ? 1.8 : 1.0)

            // 頭像內容
            if player.isAlive {
                Text(GameEmoji.ninja)
                    .font(.system(size: cardW * 0.52))
            } else {
                Image(systemName: "xmark")
                    .font(.system(size: cardW * 0.36, weight: .bold))
                    .foregroundStyle(Color.red.opacity(0.6))
            }

            // 右上角狀態點
            VStack {
                HStack {
                    Spacer()
                    statusDot
                        .padding(3)
                }
                Spacer()
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 底部資訊區：名字獨立一行 + 榮譽/手牌一行
    private var infoBar: some View {
        VStack(spacing: 1) {
            // 第一行：玩家名字
            Text(player.displayName)
                .font(.system(size: nameFontSize, weight: isCurrentUser ? .bold : .medium))
                .foregroundStyle(nameColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)

            // 第二行：榮譽 + 手牌
            HStack(spacing: 4) {
                HStack(spacing: 1) {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: smallFontSize))
                        .foregroundStyle(Theme.honorTokenColor)
                    Text("\(honorCount)")
                        .font(.system(size: smallFontSize + 1, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                HStack(spacing: 1) {
                    Image(systemName: "rectangle.portrait.fill")
                        .font(.system(size: smallFontSize))
                        .foregroundStyle(Theme.textTertiary)
                    Text("\(handCount)")
                        .font(.system(size: smallFontSize + 1, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .background(Color.black.opacity(0.30))
    }

    /// 狀態點（頭像右上角）
    @ViewBuilder
    private var statusDot: some View {
        switch player.status {
        case .waiting:
            Circle()
                .fill(Color.yellow)
                .frame(width: statusDotSize, height: statusDotSize)
                .overlay(Circle().stroke(Color.black.opacity(0.4), lineWidth: 0.5))
        case .acted:
            Circle()
                .fill(Theme.success)
                .frame(width: statusDotSize, height: statusDotSize)
                .overlay(
                    Image(systemName: "checkmark")
                        .font(.system(size: statusDotSize * 0.55, weight: .black))
                        .foregroundStyle(.white)
                )
        case .dead:
            EmptyView()
        }
    }

    /// 卡片邊框（行動/目標/自己）
    @ViewBuilder
    private var cardBorderOverlay: some View {
        if isCurrentActor {
            RoundedRectangle(cornerRadius: 9)
                .stroke(Color.yellow.opacity(0.75), lineWidth: 1.8)
        } else if isTargeted {
            RoundedRectangle(cornerRadius: 9)
                .stroke(
                    Theme.accentWarm,
                    style: StrokeStyle(lineWidth: 1.8, dash: [5, 3])
                )
        } else if isCurrentUser {
            RoundedRectangle(cornerRadius: 9)
                .stroke(Theme.accent.opacity(0.6), lineWidth: 1.2)
        } else {
            RoundedRectangle(cornerRadius: 9)
                .stroke(Color.white.opacity(0.08), lineWidth: 0.7)
        }
    }

    /// 角落徽章（目標圖示 / 百變者標記）
    @ViewBuilder
    private var cornerBadges: some View {
        if isTargeted && player.isAlive {
            Image(systemName: "scope")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.accentWarm)
                .background(
                    Circle().fill(Theme.backgroundPrimary.opacity(0.85))
                        .frame(width: 15, height: 15)
                )
                .offset(x: cardW * 0.5 - 6, y: cardH * 0.5 - 6)
        }

        if isShapeshifterTarget && player.isAlive {
            Text("🔄")
                .font(.system(size: 9))
                .background(
                    Circle().fill(Theme.backgroundPrimary.opacity(0.85))
                        .frame(width: 14, height: 14)
                )
                .offset(x: -(cardW * 0.5 - 6), y: cardH * 0.5 - 6)
        }
    }

    // MARK: - Computed Properties

    private var cardBackground: some ShapeStyle {
        if let fc = player.factionCard, showFaction {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [
                        Theme.color(for: fc.faction).opacity(0.18),
                        Theme.backgroundSecondary
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        return AnyShapeStyle(Theme.backgroundSecondary.opacity(0.92))
    }

    private var avatarBackground: some ShapeStyle {
        if let fc = player.factionCard, showFaction {
            return AnyShapeStyle(Theme.color(for: fc.faction).opacity(0.25))
        }
        if isCurrentActor {
            return AnyShapeStyle(Color.yellow.opacity(0.18))
        }
        return AnyShapeStyle(Color.white.opacity(0.08))
    }

    private var avatarBorderColor: Color {
        if isCurrentActor { return Color.yellow.opacity(0.8) }
        if isCurrentUser { return Theme.accent.opacity(0.7) }
        if let fc = player.factionCard, showFaction {
            return Theme.color(for: fc.faction).opacity(0.7)
        }
        return Color.white.opacity(0.25)
    }

    private var nameColor: Color {
        if !player.isAlive { return Theme.textTertiary }
        if isCurrentActor { return Color.yellow }
        if isCurrentUser { return Theme.accent }
        return Theme.textPrimary
    }
}

// MARK: - Preview

#if DEBUG
struct GameTableView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // 4人
            ZStack {
                Color.black.ignoresSafeArea()
                GameTableView(
                    players: makeMockPlayers(count: 4),
                    currentPlayerId: "1",
                    playerHandCounts: ["1": 2, "2": 1, "3": 0, "4": 3],
                    showFactions: false,
                    currentActorId: "2",
                    targetedPlayerId: "4"
                )
                .frame(width: 340, height: 340)
            }
            .previewDisplayName("4 人")

            // 8人
            ZStack {
                Color.black.ignoresSafeArea()
                GameTableView(
                    players: makeMockPlayers(count: 8),
                    currentPlayerId: "1",
                    playerHandCounts: Dictionary(uniqueKeysWithValues: (1...8).map { ("\($0)", $0 % 4) }),
                    showFactions: true,
                    currentActorId: "3",
                    revealedFactionPlayerIds: ["2", "5"]
                )
                .frame(width: 340, height: 340)
            }
            .previewDisplayName("8 人（顯示流派）")

            // 11人
            ZStack {
                Color.black.ignoresSafeArea()
                GameTableView(
                    players: makeMockPlayers(count: 11),
                    currentPlayerId: "1",
                    playerHandCounts: Dictionary(uniqueKeysWithValues: (1...11).map { ("\($0)", $0 % 3) }),
                    showFactions: false,
                    shapeshifterTargetedPlayerIds: ["4", "7"]
                )
                .frame(width: 360, height: 360)
            }
            .previewDisplayName("11 人")
        }
    }

    static func makeMockPlayers(count: Int) -> [Player] {
        let factions: [Faction] = [.lotus, .crane, .lotus, .crane, .crane, .lotus, .crane, .lotus, .crane, .lotus, .crane]
        return (1...count).map { i in
            var p = Player.mock(id: "\(i)", displayName: "P\(i)", isHost: i == 1)
            p.factionCard = FactionCard(faction: factions[(i - 1) % factions.count], number: i)
            if i == 3 { p.isAlive = false }
            return p
        }
    }
}
#endif
