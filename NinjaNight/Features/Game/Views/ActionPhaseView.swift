//
//  ActionPhaseView.swift
//  NinjaNight
//
//  從 GameView.swift 抽出的行動階段視圖
//

import SwiftUI

struct ActionPhaseView: View {
    @ObservedObject var viewModel: GameViewModel

    /// 篩選出當前子階段可用的牌
    private var availableCards: [NinjaCard] {
        guard let subPhase = viewModel.subPhase else { return [] }
        return viewModel.myHand.filter { $0.type == subPhase.cardType }
    }
    
    /// 是否有可用的牌
    private var hasAvailableCards: Bool {
        !availableCards.isEmpty
    }
    /// 被攻擊時，反制牌的高亮索引
    private var counterHighlightIndices: Set<Int> {
        guard viewModel.counterCardService.shouldShowCounterPrompt else { return [] }
        let counterIds = Set(viewModel.counterCardService.availableCounters.map { $0.id })
        var indices = Set<Int>()
        for (i, card) in viewModel.myHand.enumerated() {
            if counterIds.contains(card.id) {
                indices.insert(i)
            }
        }
        return indices
    }
    
    /// 攻擊抖動狀態
    @State private var attackShakeOffset: CGFloat = 0
    /// 跳過確認 dialog
    @State private var showSkipConfirmation = false
    
    var body: some View {
        GeometryReader { geometry in
            let totalHeight = geometry.size.height
            let isExecution = viewModel.step == .execution
            let isCompactHeight = totalHeight < 740
            let handCardsTopPadding: CGFloat = 8
            let pendingStripHeight: CGFloat = 57
            let bottomSectionSpacing: CGFloat = 8
            // 行動內容與底部用固定高度，遊戲桌用 maxHeight: .infinity 吃掉所有剩餘空間
            let actionContentHeight: CGFloat = isCompactHeight ? (isExecution ? 125 : 112) : (isExecution ? 138 : 118)
            // 壓縮遊戲桌區域，換取更大的手牌展示空間
            let handRowHeight: CGFloat = isCompactHeight ? 112 : 128
            let bottomAreaHeight: CGFloat = handRowHeight + bottomSectionSpacing + pendingStripHeight
            // 手牌區有上方 8pt padding，卡牌高度需扣除此空間
            let adaptiveCardHeight = max(handRowHeight - handCardsTopPadding, 56)
            let adaptiveCardWidth = adaptiveCardHeight * (70.0 / 95.0)
            
            VStack(spacing: 0) {
                // ═══════════════════════════════════════════════
                // 區域 1：遊戲桌 — 吃掉所有剩餘高度，不留 filler
                // ═══════════════════════════════════════════════
                GameTableSection(
                    players: viewModel.players,
                    currentPlayerId: viewModel.currentPlayer?.id ?? "",
                    playerHandCounts: viewModel.playerHandCounts,
                    currentActorId: viewModel.currentExecution?.playerId,
                    targetedPlayerId: viewModel.selectedTargetId,
                    revealedFactionPlayerIds: viewModel.revealedFactionPlayerIds,
                    playerHonorTokens: viewModel.playerHonorTokens,
                    shapeshifterTargetedPlayerIds: viewModel.shapeshifterTargetedPlayerIds
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                // ═══════════════════════════════════════════════
                // 區域 3：行動內容（固定高度）
                // ═══════════════════════════════════════════════
                actionContentArea
                    .frame(height: actionContentHeight)
                    .clipped()
                    .animation(.easeInOut(duration: 0.35), value: viewModel.subPhase)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))

                // ═══════════════════════════════════════════════
                // 區域 4：手牌區 | 按鈕區（固定高度，緊貼工具列）
                // ═══════════════════════════════════════════════
                bottomControlsRow(cardHeight: adaptiveCardHeight, cardWidth: adaptiveCardWidth)
                    .frame(height: bottomAreaHeight)
                    .clipped()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
    
    // MARK: - 區域 2：執行階段横幅（ExecutionQueueView）
    
    @ViewBuilder
    private var subPhaseHeader: some View {
        ExecutionQueueView(
            subPhase: viewModel.subPhase,
            step: viewModel.step,
            queueEntries: viewModel.syncedExecutionQueue
        )
    }
    
    // MARK: - 區域 3：行動內容
    
    @ViewBuilder
    private var actionContentArea: some View {
        switch viewModel.step {
        case .cardSelection, nil:
            cardSelectionContent
        case .execution:
            executionQueueInfoPanel()
        case .draft1, .draft2:
            EmptyView()
        }
    }
    
    // MARK: - 區域 4：底部控制列（手牌 + 按鈕 + 進度條）

    private func bottomControlsRow(cardHeight: CGFloat, cardWidth: CGFloat) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let isCompactWidth = width < 390
            let handCardsWidthRatio: CGFloat = isCompactWidth ? 0.62 : 0.66
            VStack(spacing: 0) {
                // 手牌 + 按鈕（佔 bottomAreaHeight - 57pt）
                HStack(spacing: 0) {
                    HandCardsSection(
                        cards: viewModel.myHand,
                        selectedIndices: $viewModel.selectedCardIndices,
                        availableCardType: viewModel.step == .cardSelection ? viewModel.subPhase?.cardType : nil,
                        highlightedIndices: counterHighlightIndices,
                        cardHeight: cardHeight,
                        cardWidth: cardWidth
                    )
                    .frame(width: width * handCardsWidthRatio)
                    .clipped()

                    actionButtonsArea
                        .frame(width: width * (1 - handCardsWidthRatio))
                        .clipped()
                }
                .frame(maxHeight: .infinity)

                // 8pt 間距：手牌區與進度條之間
                Spacer().frame(height: 8)

                // 進度條區塊（57pt）— 縮小彈窗時恰好遮住此區域
                pendingPlayersStrip
                    .frame(height: 57)
            }
        }
    }

    // MARK: - 區域 4.3：等待玩家進度條
    // 57pt 高，與縮小後彈窗完全重疊；平時顯示尚未完成操作的玩家

    private var pendingPlayersStrip: some View {
        HStack(spacing: Spacing.sm) {
            pendingStripContent
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            ZStack(alignment: .top) {
                Theme.backgroundPrimary.opacity(0.6)
                Rectangle()
                    .fill(Theme.textTertiary.opacity(0.18))
                    .frame(height: 0.5)
            }
        )
    }

    @ViewBuilder
    private var pendingStripContent: some View {
        switch viewModel.step {
        case .cardSelection:
            if viewModel.waitingPlayerNames.isEmpty {
                Label("所有玩家已完成出牌", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundColor(Theme.success)
            } else {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "hourglass")
                        .font(.caption2)
                        .foregroundColor(Theme.textTertiary)
                    (
                        Text("等待：").foregroundColor(Theme.textTertiary)
                        + Text(viewModel.waitingPlayerNames.joined(separator: "、"))
                            .foregroundColor(Theme.textSecondary)
                            .fontWeight(.medium)
                    )
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.tail)
                }
            }
        case .execution:
            Label("執行階段進行中", systemImage: "bolt.fill")
                .font(.caption.weight(.medium))
                .foregroundColor(Theme.accent.opacity(0.8))
        default:
            EmptyView()
        }
    }
    
    // MARK: - 區域 4.2：按鈕區
    // 職責：統一管理所有階段的行動按鈕
    // - 選牌階段：確認出牌、跳過
    // - 執行階段：確認揭示、選擇目標確認、反制確認等
    // - 等待狀態：顯示等待提示
    
    @ViewBuilder
    private var actionButtonsArea: some View {
        VStack(spacing: Spacing.xs) {
            switch viewModel.step {
            case .cardSelection:
                cardSelectionButtons
            case .execution:
                executionButtons
            case .draft1, .draft2:
                EmptyView()
            case nil:
                statusChip(icon: "arrow.triangle.2.circlepath", text: "同步中", tint: Theme.textTertiary)
            }
        }
        .padding(.horizontal, Spacing.sm)
        .frame(maxHeight: .infinity, alignment: .center)
    }
    
    // MARK: - 選牌階段按鈕
    
    @ViewBuilder
    private var cardSelectionButtons: some View {
        if viewModel.needsMyAction {
            if hasAvailableCards {
                Button(action: { Task { await submitSelectedCards() } }) {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "paperplane.fill")
                        Text(viewModel.selectedCardIndices.isEmpty ? "送出選牌" : "送出 \(viewModel.selectedCardIndices.count) 張")
                    }
                    .font(Typography.titleSmall)
                    .fontWeight(.semibold)
                    .foregroundColor(Theme.backgroundPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.sm)
                    .background(viewModel.selectedCardIndices.isEmpty ? Color.gray : Theme.honorTokenColor)
                    .cornerRadius(Spacing.radiusMedium)
                }
                .disabled(viewModel.selectedCardIndices.isEmpty)

                Button(action: {
                    showSkipConfirmation = true
                }) {
                    HStack(spacing: Spacing.xxs) {
                        Image(systemName: "forward.end")
                        Text("略過本子階段")
                    }
                    .font(Typography.bodyMedium)
                    .foregroundColor(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.xs)
                    .background(Theme.backgroundSecondary.opacity(0.65))
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                            .stroke(Theme.textTertiary.opacity(0.35), lineWidth: 1)
                    )
                    .cornerRadius(Spacing.radiusMedium)
                }
                .alert("確認跳過", isPresented: $showSkipConfirmation) {
                    Button("取消", role: .cancel) { }
                    Button("確認跳過", role: .destructive) {
                        Task { await viewModel.submitCardSelection(cards: []) }
                    }
                } message: {
                    Text("你有可用牌，確定要略過本子階段嗎？")
                }
            } else {
                Button(action: { Task { await viewModel.submitCardSelection(cards: []) } }) {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "paperplane")
                        Text("本階段直接跳過")
                    }
                    .font(Typography.titleSmall)
                    .fontWeight(.semibold)
                    .foregroundColor(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.sm)
                    .background(Theme.craneColor.opacity(0.5))
                    .cornerRadius(Spacing.radiusMedium)
                }
            }
        } else {
            EmptyView()
        }
    }
    
    // MARK: - 執行階段按鈕
    
    @ViewBuilder
    private var executionButtons: some View {
        switch viewModel.executionPhaseState {
        case .underAttack:
            counterAttackButtons
            
        case .killDecision:
            executionStatusIndicator(icon: "bolt.shield.fill", text: "上忍決策中")
            
        case .troublemakerReveal:
            executionStatusIndicator(icon: "theatermasks.fill", text: "搗蛋鬼揭示中")
            
        case .soulTraderInteraction:
            executionStatusIndicator(icon: "hands.sparkles.fill", text: "靈魂商販互動中")
            
        case .gravediggerInteraction:
            executionStatusIndicator(icon: "figure.strengthtraining.traditional", text: "掘墓人互動中")
            
        case .shapeshifterInteraction:
            executionStatusIndicator(icon: "arrow.triangle.2.circlepath.circle.fill", text: "百變者互動中")
            
        case .selectingTarget:
            executionStatusIndicator(icon: "scope", text: "請在彈窗選擇目標")
            
        case .myRevealResult:
            executionStatusIndicator(icon: "eye.fill", text: "情報揭示中")
            
        case .waitingForKillDecision(let attackerName):
            executionStatusIndicator(
                icon: "hourglass.circle.fill",
                prefix: "等待 ",
                highlighted: attackerName,
                suffix: " 決策"
            )
            
        case .waitingForCounterAttack(let targetName):
            executionStatusIndicator(
                icon: "hourglass.circle.fill",
                prefix: "等待 ",
                highlighted: targetName,
                suffix: " 回應攻擊"
            )
            
        case .waitingForTargetSelection:
            executionStatusIndicator(icon: "hourglass.circle.fill", text: "等待玩家選目標")
            
        case .waitingForRevealConfirmation:
            executionStatusIndicator(icon: "hourglass.circle.fill", text: "等待玩家確認情報")
            
        case .waiting:
            executionStatusIndicator(icon: "hourglass.circle.fill", text: "等待下一張執行")
        }
    }
    
    // MARK: - 反制攻擊按鈕（placeholder）
    
    @ViewBuilder
    private var counterAttackButtons: some View {
        Button(action: { Task { await confirmBeingAttacked() } }) {
            HStack(spacing: Spacing.xxs) {
                Image(systemName: "checkmark.circle.fill")
                Text("確認")
            }
            .font(.subheadline.bold())
            .foregroundColor(Theme.backgroundPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.sm)
            .background(Theme.honorTokenColor)
            .cornerRadius(Spacing.radiusMedium)
        }
    }
    
    private func statusChip(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: Spacing.xxs) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(tint)
            Text(text)
                .font(.caption.bold())
                .foregroundColor(tint)
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xxs)
        .background(
            Capsule()
                .fill(tint.opacity(0.15))
        )
    }

    private func executionStatusIndicator(icon: String, text: String) -> some View {
        statusChip(icon: icon, text: text, tint: Theme.accent)
    }

    private func executionStatusIndicator(
        icon: String,
        prefix: String,
        highlighted: String,
        suffix: String
    ) -> some View {
        HStack(spacing: Spacing.xxs) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(Theme.accent)
            (
                Text(prefix).foregroundColor(Theme.accent)
                +
                Text(highlighted).foregroundColor(Theme.honorTokenColor).fontWeight(.semibold)
                +
                Text(suffix).foregroundColor(Theme.accent)
            )
            .font(.caption.bold())
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xxs)
        .background(
            Capsule()
                .fill(Theme.accent.opacity(0.15))
        )
    }
    
    // MARK: - Card Selection Content
    
    @ViewBuilder
    private var cardSelectionContent: some View {
        if viewModel.needsMyAction {
            if hasAvailableCards {
                cardSelectionSection
            } else {
                noCardSection
            }
        } else {
            waitingSection
        }
    }
    
    // MARK: - Execution Content
    
    @ViewBuilder
    private var executionContent: some View {
        switch viewModel.executionPhaseState {
        case .underAttack(let attackerId):
            underAttackSection(from: attackerId)

        case .killDecision,
             .waitingForKillDecision,
             .waitingForCounterAttack,
             .troublemakerReveal,
             .soulTraderInteraction,
             .gravediggerInteraction,
             .shapeshifterInteraction,
             .selectingTarget,
             .waitingForTargetSelection,
             .myRevealResult,
             .waitingForRevealConfirmation,
             .waiting:
            Color.clear
        }
    }

    private func executionQueueInfoPanel() -> some View {
        GeometryReader { geometry in
            if viewModel.syncedExecutionQueue.isEmpty {
                Text("本子階段暫無執行卡")
                    .font(.caption2)
                    .foregroundColor(Theme.textTertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else {
                let verticalPadding = Spacing.xs
                let availableHeight = max(0, geometry.size.height - (verticalPadding * 2))
                let cardHeight = min(availableHeight, 112)
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Spacing.xs) {
                        ForEach(Array(viewModel.syncedExecutionQueue.enumerated()), id: \.offset) { index, entry in
                            let isInProgress: Bool = {
                                switch entry.status {
                                case .selectingTarget, .executing, .interacting, .awaitingConfirmation:
                                    return true
                                case .queued, .completed, .skipped:
                                    return false
                                }
                            }()
                            queueCard(
                                orderText: isInProgress ? "NOW" : "#\(index + 1)",
                                playerName: playerName(for: entry.playerId),
                                entry: entry,
                                cardHeight: cardHeight
                            )
                            
                            if index < viewModel.syncedExecutionQueue.count - 1 {
                                queueArrow(cardHeight: cardHeight)
                            }
                        }
                    }
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, verticalPadding)
                }
                .clipped()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }
    
    private func queueCard(
        orderText: String,
        playerName: String,
        entry: ExecutionQueueEntry,
        cardHeight: CGFloat
    ) -> some View {
        let cardType = NinjaCardType(rawValue: entry.cardType)
        let cardColor = cardType?.themeColor ?? Theme.cardBackground
        let isCurrent: Bool = {
            switch entry.status {
            case .selectingTarget, .executing, .interacting, .awaitingConfirmation:
                return true
            case .queued, .completed, .skipped:
                return false
            }
        }()
        let statusColor = queueStatusColor(entry.status)
        let targetText = (entry.targetNames ?? []).joined(separator: "、")
        
        return VStack(alignment: .leading, spacing: Spacing.xxs) {
            HStack(spacing: Spacing.xs) {
                Text(playerName)
                    .font(.caption.bold())
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                Text(entry.status.displayText)
                    .font(.caption2.bold())
                    .foregroundColor(statusColor)
            }

            HStack(spacing: Spacing.xxs) {
                Text(cardType?.emoji ?? "🎴")
                Text("\(cardType?.displayName ?? entry.cardType) #\(entry.cardNumber)")
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(1)
            }

            if !targetText.isEmpty {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "scope")
                        .font(.caption2)
                    Text(targetText)
                        .font(.caption2)
                        .lineLimit(1)
                }
                .foregroundColor(Theme.textPrimary)
            } else if let note = entry.note {
                Text(note)
                    .font(.caption2)
                    .foregroundColor(Theme.textTertiary)
                    .lineLimit(1)
            }

            Text(orderText)
                .font(.caption2.monospacedDigit().bold())
                .foregroundColor(isCurrent ? Theme.backgroundPrimary : Theme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(isCurrent ? Theme.honorTokenColor : Theme.cardBackground.opacity(0.75))
                )
        }
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, Spacing.xs)
        .frame(width: 152, height: cardHeight, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusSmall)
                .fill(cardColor.opacity(isCurrent ? 0.30 : 0.16))
        )
        .clipShape(RoundedRectangle(cornerRadius: Spacing.radiusSmall))
        .overlay(
            RoundedRectangle(cornerRadius: Spacing.radiusSmall)
                .stroke(isCurrent ? Theme.honorTokenColor.opacity(0.9) : Theme.textTertiary.opacity(0.22), lineWidth: 1)
        )
    }
    
    private func queueArrow(cardHeight: CGFloat) -> some View {
        Image(systemName: "chevron.right")
            .font(.caption.bold())
            .foregroundColor(Theme.textTertiary)
            .padding(.horizontal, 2)
            .frame(height: cardHeight)
    }

    private func playerName(for id: String) -> String {
        viewModel.players.first(where: { $0.id == id })?.displayName ?? "Unknown"
    }
    
    private func queueStatusColor(_ status: ExecutionQueueStatus) -> Color {
        switch status {
        case .queued:
            return Theme.textTertiary
        case .selectingTarget:
            return Theme.warning
        case .executing:
            return Theme.honorTokenColor
        case .interacting:
            return Theme.accent
        case .awaitingConfirmation:
            return Theme.info
        case .completed:
            return Theme.success
        case .skipped:
            return Theme.textTertiary
        }
    }
    
    // MARK: - Under Attack Section
    // 職責：僅顯示被攻擊的資訊，按鈕由 actionButtonsArea 處理
    
    @ViewBuilder
    private func underAttackSection(from attackerId: String) -> some View {
        let attackerName = viewModel.players.first { $0.id == attackerId }?.displayName ?? "未知"
        let cardType = viewModel.pendingInteraction?.data?["cardType"] ?? "blindAssassin"
        let cardName = cardType == "jonin" ? "上忍" : "盲眼刺客"
        
        VStack(spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(Theme.error)
                Text("警戒狀態")
                    .font(Typography.bodyLarge)
                    .fontWeight(.semibold)
                    .foregroundColor(Theme.error)
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xxs)
            .background(
                Capsule()
                    .fill(Theme.error.opacity(0.15))
            )
            .symbolEffect(.pulse)

            Text("你受到攻擊")
                .font(Typography.titleMedium)
                .fontWeight(.semibold)
                .foregroundColor(Theme.textPrimary)

            (
                Text("來源：").foregroundColor(Theme.textSecondary)
                +
                Text(attackerName).foregroundColor(Theme.accent).fontWeight(.semibold)
                +
                Text("  ｜  牌型：\(cardName)").foregroundColor(Theme.textSecondary)
            )
            .font(Typography.bodyMedium)
            .multilineTextAlignment(.center)

            Text("請使用右側按鈕確認本次攻擊結果")
                .font(Typography.bodyMedium)
                .foregroundColor(Theme.textTertiary)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(Theme.backgroundSecondary.opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .stroke(Theme.error.opacity(0.6), lineWidth: 3)
                .scaleEffect(1.02)
                .opacity(0.8)
        )
        .offset(x: attackShakeOffset)
        .onAppear {
            // 觸發抖動效果
            HapticManager.warning()
            withAnimation(.default.repeatCount(6, autoreverses: true).speed(8)) {
                attackShakeOffset = 4
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation { attackShakeOffset = 0 }
            }
        }
    }
    
    // MARK: - Actions
    
    /// 確認被攻擊（按鈕區使用）
    private func confirmBeingAttacked() async {
        await viewModel.submitConfirmation(confirmed: true)
    }
    
    // MARK: - Card Selection Section
    
    private var cardSelectionSection: some View {
        VStack(spacing: Spacing.xs) {
            // 提示文字
            if hasAvailableCards {
                Text("從下方手牌選擇本子階段要出的牌")
                    .font(.subheadline)
                    .foregroundColor(Theme.textPrimary)
                
                // 已選擇的牌數量提示
                if !viewModel.selectedCardIndices.isEmpty {
                    HStack(spacing: Spacing.xxs) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(Theme.honorTokenColor)
                        Text("已選擇 \(viewModel.selectedCardIndices.count) 張牌")
                            .foregroundColor(Theme.honorTokenColor)
                    }
                    .font(.caption)
                }
            } else {
                Image(systemName: "hand.raised.slash")
                    .font(.system(size: 28))
                    .foregroundColor(Theme.textTertiary)
                
                Text("本階段沒有可使用的牌")
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - No Card Section
    // 職責：僅顯示無牌提示，按鈕由 actionButtonsArea 處理
    
    private var noCardSection: some View {
        VStack(spacing: Spacing.xxs) {
            Image(systemName: "hand.raised.slash")
                .font(.system(size: 22))
                .foregroundColor(Theme.textTertiary)
            
            Text("本階段沒有可使用的牌")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(Theme.textSecondary)
                .lineLimit(1)
            
            if let subPhase = viewModel.subPhase {
                Text("需要「\(subPhase.cardType.displayName)」才能行動")
                    .font(.caption2)
                    .foregroundColor(Theme.textTertiary)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Spacing.xxs)
                    .background(
                        Capsule().fill(subPhase.themeColor.opacity(0.15))
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
            }
        }
        .padding(.vertical, Spacing.xxs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    // MARK: - Waiting Section
    
    private var waitingSection: some View {
        VStack(spacing: Spacing.md) {
            statusChip(icon: "checkmark.circle.fill", text: "已送出選牌", tint: Theme.success)

            if !viewModel.waitingPlayerNames.isEmpty {
                (
                    Text("等待：").foregroundColor(Theme.textTertiary)
                    +
                    Text(viewModel.waitingPlayerNames.joined(separator: "、"))
                        .foregroundColor(Theme.accent)
                        .fontWeight(.semibold)
                )
                .font(Typography.bodyMedium)
                .multilineTextAlignment(.center)
            } else {
                Text("等待其他玩家...")
                    .font(Typography.bodyMedium)
                    .foregroundColor(Theme.textTertiary)
            }
        }
    }
    
    // MARK: - Actions
    
    /// 提交選中的卡牌（支援多選）
    private func submitSelectedCards() async {
        guard !viewModel.selectedCardIndices.isEmpty else { return }
        
        // Haptic 回饋
        HapticManager.success()
        
        // 收集所有選中的卡牌
        let selectedCards = viewModel.selectedCardIndices.compactMap { index -> NinjaCard? in
            guard index < viewModel.myHand.count else { return nil }
            return viewModel.myHand[index]
        }
        
        await viewModel.submitCardSelection(cards: selectedCards)
    }
}
