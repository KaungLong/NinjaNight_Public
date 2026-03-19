//
//  ActionResultOverlay.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import SwiftUI

// MARK: - ActionResultType

/// 行動結果類型
enum ActionResultType: Equatable {
    /// 密探：查看目標流派牌
    case spyIntel(targetName: String, factionCard: FactionCard)

    /// 隱士：查看目標流派牌 + 一張忍者牌
    case hermitIntel(targetName: String, factionCard: FactionCard, ninjaCard: NinjaCard?)

    /// 情報收集（密探、隱士 fallback - 舊有 case，向後相容）
    case intelligence(targetName: String, factionCard: FactionCard, ninjaCard: NinjaCard?)

    /// 情報揭示確認（fallback：揭示資料不足以組成完整卡牌視圖）
    case revealConfirmation(title: String, message: String)

    /// 上忍查看 - 顯示流派牌後詢問是否擊殺
    case joninIntel(targetId: String, targetName: String, factionCard: FactionCard)

    /// 上忍擊殺確認動畫（選擇擊殺後短暫展示）
    case joninKill(targetName: String)

    /// 上忍放過確認動畫（選擇放過後短暫展示）
    case joninSpare(targetName: String)

    /// 盲眼刺客擊殺（帶專屬動畫）
    case blindAssassinKill(targetName: String)

    /// 擊殺成功
    case killSuccess(targetName: String)

    /// 擊殺被反制（通用）
    case killCountered(targetName: String, counterPlayerName: String)

    /// 殉道者反制 - 目標死亡但獲得榮譽標記
    case martyrCounter(targetName: String, attackerName: String)

    /// 還施僧反制 - 目標存活，攻擊者被反殺
    case reflectorCounter(targetName: String, attackerName: String)

    /// 騙徒效果
    case tricksterEffect(effect: TricksterEffect, description: String)

    /// 等待其他玩家
    case waitingForOthers

    /// 已經行動過
    case alreadyActed

    /// 不需要在此階段行動
    case noActionNeeded(subPhase: ActionSubPhase)

    /// 首腦勝利
    case mastermindVictory(playerName: String, faction: Faction)

    /// 反制牌使用結果（統一處理殉道者和還施僧）
    case counterUsed(counterType: CounterType, targetName: String, attackerName: String)
}

// MARK: - ActionResultOverlay

/// 行動結果覆蓋層（薄路由器）
/// 顯示行動執行後的結果或狀態提示，具體子 View 在 Results/ 目錄
struct ActionResultOverlay: View {

    // MARK: - Properties

    let resultType: ActionResultType
    let onDismiss: () -> Void
    /// 上忍擊殺確認回調，傳入 (shouldKill, targetId)
    let onJoninKillConfirm: ((Bool, String) -> Void)?
    let isMinimized: Bool
    let onRequestMinimize: (() -> Void)?
    let isMinimizable: Bool

    // MARK: - Animation Timing Constants

    private enum AnimationTiming {
        static let dismissDelay: Duration = .milliseconds(300)
    }

    // MARK: - State

    @State private var showContent = false

    // MARK: - Initialization

    init(
        resultType: ActionResultType,
        onDismiss: @escaping () -> Void,
        onJoninKillConfirm: ((Bool, String) -> Void)? = nil,
        isMinimized: Bool = false,
        onRequestMinimize: (() -> Void)? = nil,
        isMinimizable: Bool = true
    ) {
        self.resultType = resultType
        self.onDismiss = onDismiss
        self.onJoninKillConfirm = onJoninKillConfirm
        self.isMinimized = isMinimized
        self.onRequestMinimize = onRequestMinimize
        self.isMinimizable = isMinimizable
    }

    // MARK: - Body

    var body: some View {
        CollapsibleOverlayShell(
            backgroundOpacity: 0.7,
            isMinimized: isMinimized,
            isMinimizable: isMinimizable,
            onRequestMinimize: onRequestMinimize
        ) {
            // 內容卡片
            VStack(spacing: Spacing.lg) {
                content
            }
            .padding(Spacing.xl)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                    .fill(Theme.backgroundPrimary.opacity(0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                            .stroke(
                                LinearGradient(
                                    colors: [borderColor.opacity(0.6), borderColor.opacity(0.2)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    )
            )
            .scaleEffect(showContent ? 1.0 : 0.8)
            .opacity(showContent ? 1.0 : 0)
            .padding(.horizontal, Spacing.lg)
        }
        .animation(Theme.springAnimation, value: showContent)
        .onAppear {
            startAppearAnimation()
        }
    }

    // MARK: - Computed Properties

    private var requiresConfirmation: Bool {
        if case .joninIntel = resultType {
            return true
        }
        return false
    }

    private var borderColor: Color {
        switch resultType {
        case .spyIntel:
            return Theme.craneColor
        case .hermitIntel:
            return Theme.success
        case .intelligence, .revealConfirmation:
            return Theme.info
        case .joninIntel, .joninSpare:
            return Theme.honorTokenColor
        case .joninKill:
            return Theme.error
        case .blindAssassinKill:
            return Theme.accentWarm
        case .killSuccess:
            return Theme.error
        case .killCountered:
            return Color.purple
        case .martyrCounter:
            return Theme.martyrColor
        case .reflectorCounter:
            return Theme.reflectorColor
        case .counterUsed(let counterType, _, _):
            switch counterType {
            case .martyr: return Theme.martyrColor
            case .reflector: return Theme.reflectorColor
            }
        case .tricksterEffect:
            return Theme.tricksterColor
        case .waitingForOthers, .alreadyActed, .noActionNeeded:
            return Color.gray
        case .mastermindVictory:
            return Theme.mastermindColor
        }
    }

    // MARK: - Content Router

    @ViewBuilder
    private var content: some View {
        switch resultType {
        case .spyIntel(let targetName, let factionCard):
            SpyResultView(
                targetName: targetName,
                factionCard: factionCard,
                onDismiss: { dismissWithAnimation() }
            )

        case .hermitIntel(let targetName, let factionCard, let ninjaCard):
            HermitResultView(
                targetName: targetName,
                factionCard: factionCard,
                ninjaCard: ninjaCard,
                onDismiss: { dismissWithAnimation() }
            )

        case .intelligence(let targetName, let factionCard, let ninjaCard):
            IntelligenceResultView(
                targetName: targetName,
                factionCard: factionCard,
                ninjaCard: ninjaCard,
                showCards: true,
                onDismiss: { dismissWithAnimation() }
            )

        case .revealConfirmation(let title, let message):
            RevealConfirmationResultView(
                title: title,
                message: message,
                onDismiss: { dismissWithAnimation() }
            )

        case .joninIntel(let targetId, let targetName, let factionCard):
            JoninIntelResultView(
                targetId: targetId,
                targetName: targetName,
                factionCard: factionCard,
                showCards: true,
                onJoninKillConfirm: onJoninKillConfirm,
                dismissWithAnimation: { dismissWithAnimation() }
            )

        case .joninKill(let targetName):
            JoninKillResultView(
                targetName: targetName,
                onDismiss: { dismissWithAnimation() }
            )

        case .joninSpare(let targetName):
            JoninSpareResultView(
                targetName: targetName,
                onDismiss: { dismissWithAnimation() }
            )

        case .blindAssassinKill(let targetName):
            BlindAssassinKillResultView(
                targetName: targetName,
                onDismiss: { dismissWithAnimation() }
            )

        case .killSuccess(let targetName):
            KillSuccessResultView(
                targetName: targetName,
                onDismiss: { dismissWithAnimation() }
            )

        case .killCountered(let targetName, let counterPlayerName):
            KillCounteredResultView(
                targetName: targetName,
                counterPlayerName: counterPlayerName,
                onDismiss: { dismissWithAnimation() }
            )

        case .martyrCounter(let targetName, let attackerName):
            MartyrCounterResultView(
                targetName: targetName,
                attackerName: attackerName,
                onDismiss: { dismissWithAnimation() }
            )

        case .reflectorCounter(let targetName, let attackerName):
            ReflectorCounterResultView(
                targetName: targetName,
                attackerName: attackerName,
                onDismiss: { dismissWithAnimation() }
            )

        case .tricksterEffect(let effect, let description):
            TricksterResultView(
                effect: effect,
                description: description,
                onDismiss: { dismissWithAnimation() }
            )

        case .mastermindVictory(let playerName, let faction):
            MastermindResultView(
                playerName: playerName,
                faction: faction,
                onDismiss: { dismissWithAnimation() }
            )

        case .waitingForOthers:
            WaitingResultView()

        case .alreadyActed:
            AlreadyActedResultView(onDismiss: { dismissWithAnimation() })

        case .noActionNeeded(let subPhase):
            NoActionNeededResultView(
                subPhase: subPhase,
                onDismiss: { dismissWithAnimation() }
            )

        case .counterUsed(let counterType, let targetName, let attackerName):
            switch counterType {
            case .martyr:
                MartyrCounterResultView(
                    targetName: targetName,
                    attackerName: attackerName,
                    onDismiss: { dismissWithAnimation() }
                )
            case .reflector:
                ReflectorCounterResultView(
                    targetName: targetName,
                    attackerName: attackerName,
                    onDismiss: { dismissWithAnimation() }
                )
            }
        }
    }

    // MARK: - Shared Helper Views

    /// 結果標題（供子 View 使用）
    static func resultHeader(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: icon)
                .font(.system(size: 32))
                .foregroundStyle(Theme.info)

            Text(title)
                .font(Typography.headlineSmall)
                .fontWeight(.bold)
                .foregroundStyle(Theme.textPrimary)

            Text(subtitle)
                .font(Typography.bodyMedium)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    /// 確認關閉按鈕（供子 View 使用）
    static func makeDismissButton(onDismiss: @escaping () -> Void) -> some View {
        Button {
            onDismiss()
        } label: {
            Text("確認")
                .font(Typography.bodyMedium)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.sm)
                .background(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .fill(Theme.accent)
                )
        }
    }

    // MARK: - Animation Methods

    private func startAppearAnimation() {
        withAnimation(Theme.springAnimation) {
            showContent = true
        }
    }

    private func dismissWithAnimation() {
        withAnimation(Theme.springAnimation) {
            showContent = false
        }

        Task { @MainActor in
            try? await Task.sleep(for: AnimationTiming.dismissDelay)
            onDismiss()
        }
    }
}

// MARK: - Preview

#if DEBUG
struct ActionResultOverlay_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            ActionResultOverlay(
                resultType: .intelligence(
                    targetName: "小明",
                    factionCard: FactionCard(faction: .lotus, number: 2),
                    ninjaCard: nil
                ),
                onDismiss: {}
            )
            .previewDisplayName("Intelligence - Spy")

            ActionResultOverlay(
                resultType: .killSuccess(targetName: "小美"),
                onDismiss: {}
            )
            .previewDisplayName("Kill Success")

            ActionResultOverlay(
                resultType: .waitingForOthers,
                onDismiss: {}
            )
            .previewDisplayName("Waiting")
        }
    }
}
#endif
