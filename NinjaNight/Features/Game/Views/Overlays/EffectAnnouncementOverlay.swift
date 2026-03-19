//
//  EffectAnnouncementOverlay.swift
//  NinjaNight
//
//  行動效果廣播彈窗（全體玩家可見）
//  當 Host 在 SyncGameState.effectAnnouncement 寫入公告時，所有客戶端顯示此動畫
//

import SwiftUI

// MARK: - EffectAnnouncementOverlay

/// 全體玩家可見的效果廣播彈窗
/// 設計原則：僅含公開資訊，不揭露私有情報（流派牌/手牌內容）
struct EffectAnnouncementOverlay: View {

    let announcement: EffectAnnouncement
    /// 當前玩家 ID（用來判斷是否為本人行動）
    let currentUserId: String
    let onDismiss: () -> Void

    @State private var showContent = false
    @State private var iconScale: CGFloat = 0.4
    @State private var iconOpacity: Double = 0
    @State private var pulseScale: CGFloat = 1.0

    private var cardType: NinjaCardType? {
        NinjaCardType(rawValue: announcement.cardType)
    }

    private var isMyAction: Bool {
        announcement.actorId == currentUserId
    }

    var body: some View {
        ZStack {
            // 半透明背景
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            // 中央卡片
            VStack(spacing: Spacing.lg) {
                // 卡牌圖示動畫
                iconArea

                // 標題 + 說明
                textArea
            }
            .padding(Spacing.xl)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                    .fill(Theme.backgroundPrimary.opacity(0.96))
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.radiusLarge)
                            .stroke(
                                LinearGradient(
                                    colors: [borderColor.opacity(0.6), borderColor.opacity(0.15)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    )
                    .shadow(color: borderColor.opacity(0.3), radius: 20, x: 0, y: 0)
            )
            .padding(.horizontal, Spacing.xl)
            .scaleEffect(showContent ? 1.0 : 0.75)
            .opacity(showContent ? 1 : 0)
        }
        .animation(Theme.springAnimation, value: showContent)
        .onAppear {
            withAnimation(Theme.springAnimation) { showContent = true }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                iconScale = 1.0
                iconOpacity = 1
            }
            // 自動關閉
            Task {
                try? await Task.sleep(for: .milliseconds(autoDismissMs))
                dismiss()
            }
        }
    }

    // MARK: - 自動關閉時間（毫秒）

    private var autoDismissMs: Int {
        switch cardType {
        case .blindAssassin, .jonin:
            return 2500
        case .spy, .hermit:
            return 3000
        default:
            return 2500
        }
    }

    // MARK: - 圖示區域

    @ViewBuilder
    private var iconArea: some View {
        ZStack {
            // 脈衝光暈
            Circle()
                .stroke(borderColor.opacity(0.3), lineWidth: 2)
                .frame(width: 88, height: 88)
                .scaleEffect(pulseScale)
                .animation(.easeOut(duration: 1.2).repeatForever(autoreverses: true), value: pulseScale)

            // 背景圓
            Circle()
                .fill(borderColor.opacity(0.15))
                .frame(width: 76, height: 76)

            // 卡牌 Emoji
            Text(cardEmoji)
                .font(.system(size: 36))
                .scaleEffect(iconScale)
                .opacity(iconOpacity)
        }
        .onAppear {
            pulseScale = 1.12
        }
    }

    // MARK: - 文字區域

    @ViewBuilder
    private var textArea: some View {
        VStack(spacing: Spacing.sm) {
            // 角色標籤
            Text(cardLabel)
                .font(Typography.captionMedium)
                .fontWeight(.semibold)
                .foregroundStyle(borderColor)
                .tracking(2)

            // 主要動作文字
            Text(actionTitle)
                .font(Typography.headlineSmall)
                .fontWeight(.bold)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)

            // 說明（行動者 → 目標）
            if let desc = actionDescription {
                Text(desc)
                    .font(Typography.bodyMedium)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            // 「我的行動」標注
            if isMyAction {
                Text("你的行動")
                    .font(Typography.captionSmall)
                    .foregroundStyle(borderColor.opacity(0.8))
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill(borderColor.opacity(0.12))
                    )
            }
        }
    }

    // MARK: - 計算屬性

    private var borderColor: Color {
        if announcement.isKill { return Theme.error }
        if announcement.isSpare { return Theme.honorTokenColor }
        switch cardType {
        case .spy:      return Theme.craneColor
        case .hermit:   return Theme.success
        case .jonin:    return Theme.honorTokenColor
        default:        return Theme.accent
        }
    }

    private var cardEmoji: String {
        switch cardType {
        case .spy:           return "🔍"
        case .hermit:        return "🏠"
        case .blindAssassin: return GameEmoji.swords
        case .jonin:         return "👑"
        default:             return "🎴"
        }
    }

    private var cardLabel: String {
        switch cardType {
        case .spy:           return "密探"
        case .hermit:        return "隱士"
        case .blindAssassin: return "盲眼刺客"
        case .jonin:         return "上忍"
        default:             return "忍術"
        }
    }

    private var actionTitle: String {
        if announcement.isKill {
            return "擊殺令下達"
        }
        if announcement.isSpare {
            return "網開一面"
        }
        switch cardType {
        case .spy:
            return "密探偵查中"
        case .hermit:
            return "隱士洞察中"
        case .blindAssassin:
            return "盲眼刺客出手"
        case .jonin:
            return "上忍偵查中"
        default:
            return "效果發動"
        }
    }

    private var actionDescription: String? {
        guard let targetName = announcement.targetName else {
            return "\(announcement.actorName) 正在行動"
        }
        if announcement.isKill {
            return "\(announcement.actorName) 選擇擊殺 \(targetName)"
        }
        if announcement.isSpare {
            return "\(announcement.actorName) 選擇放過 \(targetName)"
        }
        switch cardType {
        case .spy:
            return "\(announcement.actorName) 正在查看 \(targetName) 的流派"
        case .hermit:
            return "\(announcement.actorName) 正在洞察 \(targetName) 的秘密"
        case .blindAssassin:
            return "\(announcement.actorName) 鎖定了 \(targetName)"
        case .jonin:
            return "\(announcement.actorName) 正在查看 \(targetName) 的身份"
        default:
            return "\(announcement.actorName) → \(targetName)"
        }
    }

    // MARK: - Dismiss

    private func dismiss() {
        withAnimation(Theme.springAnimation) {
            showContent = false
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            onDismiss()
        }
    }
}
