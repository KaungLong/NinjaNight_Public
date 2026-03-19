//
//  GameView.swift
//  NinjaNight
//
//  狀態同步架構 - 遊戲主畫面
//

import SwiftUI

// MARK: - GameView

/// 遊戲主畫面
/// 根據遊戲狀態顯示不同階段的 UI
struct GameView: View {

    // MARK: - Properties

    @ObservedObject var viewModel: GameViewModel
    @ObservedObject var draftViewModel: DraftViewModel
    
    let gameId: String
    let currentUserId: String
    let onExit: (() -> Void)?

    // MARK: - State

    @State private var showExitConfirmation = false
    @State private var hasStarted = false
    @State private var showGameLog = false
    @State private var showPlayerInfo = false
    @State private var isEffectOverlayMinimized = false
    @State private var currentAnnouncement: EffectAnnouncement?
    @State private var displayedAnnouncementId: String?

    // MARK: - Body
    
    var body: some View {
        ZStack {
            // 背景
            NNBackground()
            
            VStack(spacing: 0) {
                // 頂部導航列
                NNTopBar(
                    title: topBarTitle,
                    subtitle: topBarSubtitle,
                    leadingAction: .close { showExitConfirmation = true }
                )

                if viewModel.shouldShowConnectionBanner {
                    connectionStatusBanner
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                if let participationBanner = viewModel.participationStatusBannerText {
                    observerModeBanner(text: participationBanner)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // 根據階段顯示內容（帶過渡動畫）
                contentView
                    .phaseTransition(phase: "\(viewModel.phase)")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                
                // 固定底部工具列
                GameToolbar(
                    logService: viewModel.gameLogService,
                    players: viewModel.players,
                    currentPlayerId: currentUserId,
                    viewerId: currentUserId,
                    isGameEnded: viewModel.phase == .finished,
                    round: viewModel.round,
                    subPhase: viewModel.phase == .action ? viewModel.subPhase : nil,
                    step: viewModel.phase == .action ? viewModel.step : nil,
                    showGameLog: $showGameLog,
                    showPlayerInfo: $showPlayerInfo
                )
            }
            
            // 遊戲日誌面板（從底部滑出）
            if showGameLog {
                gameLogPanelOverlay
                    .zIndex(120)
            }
            
            // 玩家狀態面板（從底部滑出）
            if showPlayerInfo {
                playerInfoPanelOverlay
                    .zIndex(120)
            }
            
            // 即時公告（頂部 toast）
            GameLogAnnouncement(
                logService: viewModel.gameLogService,
                viewerId: currentUserId,
                isGameEnded: viewModel.phase == .finished
            )

            // 效果彈窗（單一入口）
            effectOverlayHost
                .zIndex(utilityPanelIsPresented ? 20 : 80)
            
            // 效果彈窗收折條
            if let session = activeEffectOverlaySession, isEffectOverlayMinimized, !utilityPanelIsPresented {
                VStack {
                    Spacer()
                    OverlayMinimizedBar(title: session.minimizedTitle) {
                        withAnimation(Theme.springAnimation) {
                            isEffectOverlayMinimized = false
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, 66)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(60)
            }
            
            // 全體廣播效果彈窗
            if let announcement = currentAnnouncement {
                EffectAnnouncementOverlay(
                    announcement: announcement,
                    currentUserId: currentUserId,
                    onDismiss: { currentAnnouncement = nil }
                )
                .zIndex(130)
                .transition(.opacity)
            }

            // 榮譽標記獲取 overlay（殉道者反制等）
            HonorTokenOverlay(viewModel: viewModel)
                .zIndex(140)
        }
        .fullScreenCover(isPresented: $showExitConfirmation) {
            GameExitConfirmationView(
                onConfirm: {
                    showExitConfirmation = false
                    viewModel.stop()
                    onExit?()
                },
                onCancel: {
                    showExitConfirmation = false
                }
            )
        }
        .sheet(isPresented: $viewModel.showMyTokensSheet) {
            MyHonorTokensSheet(tokens: viewModel.myTokens)
        }
        .alert(item: $viewModel.disconnectedTakeoverAlert) { alert in
            Alert(
                title: Text("玩家疑似斷線"),
                message: Text("\(alert.displayName) 目前離線，是否暫時切換為 Mock 自動操作？"),
                primaryButton: .default(Text("切換為 Mock")) {
                    viewModel.confirmDisconnectedPlayerTakeover(playerId: alert.playerId)
                },
                secondaryButton: .cancel(Text("稍後")) {
                    viewModel.postponeDisconnectedTakeoverPrompt()
                }
            )
        }
        .task {
            await startGame()
        }
        .onChange(of: viewModel.phase) { _, newPhase in
            // 階段變化時刷新標記數據
            if newPhase == .scoring || newPhase == .finished {
                Task {
                    await viewModel.refreshAllTokenData()
                }
            }
            
            // 當進入輪抽階段時，初始化 DraftViewModel 並同步輪次
            if newPhase == .drafting {
                Logger.gameImportant("🔄 GameView: Entering drafting phase")
                draftViewModel.startDraft(with: viewModel.myHand)
            }
        }
        .onChange(of: viewModel.step) { _, newStep in
            // 監聽輪抽步驟變化，處理 Round 2 傳牌接收
            if viewModel.phase == .drafting {
                if newStep == .draft2 {
                    Logger.gameImportant("🔄 GameView: Step changed to draft2, receiving cards...")
                    Logger.gameImportant("🔄 [Debug] myHand count: \(viewModel.myHand.count), cards: \(viewModel.myHand.map { $0.displayText })")
                    // 確保 myHand 已經更新（通常會隨狀態一起更新）
                    draftViewModel.receiveCards(viewModel.myHand)
                } else if newStep == .draft1 {
                     // 可能是重新進入或初始化，視情況處理，通常 startDraft 已涵蓋
                }
            }
        }
        .onChange(of: viewModel.myHand) { _, newHand in
             // 防呆：如果在 draft2 階段手牌更新（可能是異步延遲），確保 UI 同步
             Logger.gameImportant("🎴 [Debug] myHand changed: \(newHand.count) cards, phase=\(viewModel.phase), step=\(String(describing: viewModel.step))")
             if viewModel.phase == .drafting && viewModel.step == .draft2 {
                 // 只在「等待接收牌」時同步，已選牌/棄牌/完成後不再干擾
                 guard draftViewModel.phase == .waitingForPass || draftViewModel.phase == .initialDeal else {
                     Logger.game("🚫 Skipping receiveCards: draftViewModel.phase=\(draftViewModel.phase), not waiting")
                     return
                 }
                 Logger.gameImportant("🎴 [Debug] In draft2, checking if sync needed. draftViewModel.currentHand=\(draftViewModel.currentHand.count), newHand=\(newHand.count)")
                 if draftViewModel.currentHand != newHand && !newHand.isEmpty {
                     Logger.game("🔄 GameView: Hand updated in draft2, syncing to DraftViewModel")
                     draftViewModel.receiveCards(newHand)
                 }
             }
        }
        .onDisappear {
            // 確保所有 presentation 關閉，避免污染後續視圖的 sheet 呈現
            showExitConfirmation = false
            viewModel.showMyTokensSheet = false
            viewModel.stop()
        }
        .onChange(of: activeEffectOverlaySessionId) { oldValue, newValue in
            guard oldValue != newValue else { return }
            isEffectOverlayMinimized = false
        }
        .onChange(of: viewModel.effectAnnouncement) { _, newAnnouncement in
            guard let newAnnouncement,
                  newAnnouncement.announcementId != displayedAnnouncementId else { return }
            displayedAnnouncementId = newAnnouncement.announcementId
            // 密探/隱士的廣播：自己已有私有 overlay，不重複顯示
            let cardType = NinjaCardType(rawValue: newAnnouncement.cardType)
            let isPrivateIntelCard = cardType == .spy || cardType == .hermit
            let isMyAction = newAnnouncement.actorId == currentUserId
            if isPrivateIntelCard && isMyAction { return }
            withAnimation { currentAnnouncement = newAnnouncement }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.connectionState)
    }

    
    // MARK: - Start Game
    
    private func startGame() async {
        guard !hasStarted else { return }
        hasStarted = true
        await viewModel.start()
    }

    private var utilityPanelIsPresented: Bool {
        showGameLog || showPlayerInfo
    }

    private var topBarTitle: String {
        if viewModel.phase == .factionReveal {
            return "流派確認階段"
        }
        return viewModel.phaseTitle
    }

    private var topBarSubtitle: String? {
        if viewModel.phase == .factionReveal || viewModel.round <= 1 {
            return nil
        }
        return "第 \(viewModel.round) 回合"
    }
    
    // MARK: - Top Bar (已遷移至 NNTopBar)
    
    // MARK: - Panel Overlays

    private var connectionStatusBanner: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: viewModel.connectionBannerIcon)
                .font(.system(size: 12, weight: .semibold))

            Text(viewModel.connectionBannerText)
                .font(Typography.labelMedium)
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(viewModel.connectionBannerColor)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(viewModel.connectionBannerText)
    }

    private func observerModeBanner(text: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "eye.fill")
                .font(.system(size: 12, weight: .semibold))
            Text(text)
                .font(Typography.labelMedium)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.backgroundPrimary)
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(Theme.honorTokenColor.opacity(0.92))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(text)
    }
    
    /// 遊戲日誌面板（從底部工具列上方滑出）
    private var gameLogPanelOverlay: some View {
        ZStack {
            // 半透明背景遮罩
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.spring(response: 0.3)) {
                        showGameLog = false
                    }
                }
            
            // 面板
            VStack {
                Spacer()
                GameLogPanel(
                    logService: viewModel.gameLogService,
                    isExpanded: $showGameLog,
                    viewerId: currentUserId,
                    isGameEnded: viewModel.phase == .finished,
                    round: viewModel.round
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, 60) // 底部工具列高度
            }
        }
        .transition(.opacity)
        .animation(.spring(response: 0.3), value: showGameLog)
    }
    
    /// 玩家狀態面板（從底部工具列上方滑出）
    private var playerInfoPanelOverlay: some View {
        ZStack {
            // 半透明背景遮罩
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.spring(response: 0.3)) {
                        showPlayerInfo = false
                    }
                }
            
            // 面板
            VStack {
                Spacer()
                PlayerInfoPanel(
                    players: viewModel.players,
                    currentPlayerId: currentUserId,
                    round: viewModel.round,
                    playerHonorTokens: viewModel.playerHonorTokens,
                    isExpanded: $showPlayerInfo
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, 60) // 底部工具列高度
            }
        }
        .transition(.opacity)
        .animation(.spring(response: 0.3), value: showPlayerInfo)
    }
    
    // MARK: - Content View

    private struct ActionResultOverlayConfig {
        let resultType: ActionResultType
        let onDismiss: () -> Void
        let onJoninKillConfirm: ((Bool, String) -> Void)?
    }

    private enum EffectOverlayKind {
        case actionResult(ActionResultOverlayConfig)
        case targetSelection
        case decisionInteraction
        case counterInteraction
    }

    private struct EffectOverlaySession {
        let id: String
        let minimizedTitle: String
        let kind: EffectOverlayKind
    }

    private var actionResultOverlayConfig: ActionResultOverlayConfig? {
        guard viewModel.phase == .action, viewModel.step == .execution else { return nil }

        // 上忍：先看流派，再做擊殺決策
        if let pending = viewModel.pendingInteraction,
           pending.type == .killDecision,
           pending.fromPlayerId == currentUserId,
           let info = viewModel.revealedInfo,
           let factionCard = makeFactionCard(from: info.faction) {
            return ActionResultOverlayConfig(
                resultType: .joninIntel(
                    targetId: info.targetId,
                    targetName: info.targetName,
                    factionCard: factionCard
                ),
                onDismiss: { },
                onJoninKillConfirm: { shouldKill, targetId in
                    Task { await viewModel.submitKillDecision(targetId: targetId, shouldKill: shouldKill) }
                }
            )
        }

        // 情報揭示：顯示結果並確認（含 fallback，避免因資料缺漏卡流程）
        guard case .myRevealResult(let info) = viewModel.executionPhaseState else {
            return nil
        }

        if let factionCard = makeFactionCard(from: info.faction) {
            let ninjaCard = info.cards?.first.flatMap(makeNinjaCard(from:))
            let cardType = viewModel.currentExecution.flatMap { NinjaCardType(rawValue: $0.cardType) }
            let resultType: ActionResultType
            switch cardType {
            case .spy:
                resultType = .spyIntel(targetName: info.targetName, factionCard: factionCard)
            case .hermit:
                resultType = .hermitIntel(targetName: info.targetName, factionCard: factionCard, ninjaCard: ninjaCard)
            default:
                resultType = .intelligence(targetName: info.targetName, factionCard: factionCard, ninjaCard: ninjaCard)
            }
            return ActionResultOverlayConfig(
                resultType: resultType,
                onDismiss: { Task { await viewModel.submitConfirmation(confirmed: true) } },
                onJoninKillConfirm: nil
            )
        }
        
        return ActionResultOverlayConfig(
            resultType: .revealConfirmation(
                title: info.targetName,
                message: makeRevealFallbackMessage(from: info)
            ),
            onDismiss: { Task { await viewModel.submitConfirmation(confirmed: true) } },
            onJoninKillConfirm: nil
        )
    }

    private func makeFactionCard(from info: RevealedInfo.FactionInfo?) -> FactionCard? {
        guard let info,
              let faction = Faction(rawValue: info.type) else {
            return nil
        }
        return FactionCard(faction: faction, number: info.number)
    }

    private func makeNinjaCard(from info: RevealedInfo.CardInfo) -> NinjaCard? {
        guard let type = NinjaCardType(rawValue: info.type) else { return nil }
        return NinjaCard(type: type, number: info.number)
    }
    
    private func makeRevealFallbackMessage(from info: RevealedInfo) -> String {
        if let cards = info.cards, !cards.isEmpty {
            let details = cards.map { card in
                let cardType = NinjaCardType(rawValue: card.type)
                return "\(cardType?.displayName ?? card.type)#\(card.number)"
            }.joined(separator: "、")
            return "已獲得牌面情報：\(details)。請確認後繼續。"
        }
        
        if let faction = info.faction {
            return "已獲得流派情報：\(faction.displayName)。請確認後繼續。"
        }
        
        if let tokens = info.honorTokens, !tokens.isEmpty {
            return "已獲得榮譽標記情報：\(tokens.map(String.init).joined(separator: "、")) 分。請確認後繼續。"
        }
        
        return "已完成情報揭示，請確認後繼續。"
    }

    private var shouldShowTargetSelectionOverlay: Bool {
        guard viewModel.phase == .action, viewModel.step == .execution else { return false }
        if case .selectingTarget = viewModel.executionPhaseState {
            return true
        }
        return false
    }

    private var pendingDecisionInteraction: PendingInteraction? {
        guard let pending = viewModel.pendingInteraction,
              pending.status == .waiting,
              pending.fromPlayerId == currentUserId else {
            return nil
        }

        switch pending.type {
        case .soulTraderChoice, .soulTraderViewFaction, .soulTraderViewTokens,
             .soulTraderSelectMyToken, .gravediggerChoice, .gravediggerAction,
             .shapeshifterConfirm, .confirmReveal:
            return pending
        default:
            return nil
        }
    }

    private var pendingCounterInteraction: PendingInteraction? {
        guard let pending = viewModel.pendingInteraction,
              pending.status == .waiting,
              pending.toPlayerId == currentUserId else {
            return nil
        }

        switch pending.type {
        case .counterAttack, .reflectorNotify:
            return pending
        default:
            return nil
        }
    }

    private var activeEffectOverlaySession: EffectOverlaySession? {
        if let pendingCounterInteraction {
            let title = pendingCounterInteraction.type == .counterAttack
                ? "反制牌決策"
                : "還施僧反擊通知"
            return EffectOverlaySession(
                id: "counter:\(pendingCounterInteraction.id):\(pendingCounterInteraction.type.rawValue)",
                minimizedTitle: title,
                kind: .counterInteraction
            )
        }

        if let pendingDecisionInteraction {
            return EffectOverlaySession(
                id: "decision:\(pendingDecisionInteraction.id):\(pendingDecisionInteraction.type.rawValue)",
                minimizedTitle: decisionOverlayTitle(for: pendingDecisionInteraction.type),
                kind: .decisionInteraction
            )
        }

        if shouldShowTargetSelectionOverlay,
           let execution = viewModel.currentExecution {
            return EffectOverlaySession(
                id: "target:\(execution.playerId):\(execution.cardType):\(execution.cardNumber):\(execution.cardId ?? "none")",
                minimizedTitle: "目標選擇",
                kind: .targetSelection
            )
        }

        if let config = actionResultOverlayConfig {
            return EffectOverlaySession(
                id: actionResultOverlayIdentity(from: config.resultType),
                minimizedTitle: actionResultOverlayTitle(from: config.resultType),
                kind: .actionResult(config)
            )
        }

        return nil
    }

    private var activeEffectOverlaySessionId: String {
        activeEffectOverlaySession?.id ?? ""
    }

    @ViewBuilder
    private var effectOverlayHost: some View {
        if let session = activeEffectOverlaySession {
            switch session.kind {
            case .actionResult(let config):
                ActionResultOverlay(
                    resultType: config.resultType,
                    onDismiss: config.onDismiss,
                    onJoninKillConfirm: config.onJoninKillConfirm,
                    isMinimized: isEffectOverlayMinimized,
                    onRequestMinimize: requestEffectOverlayMinimize
                )

            case .targetSelection:
                TargetSelectionOverlay(
                    viewModel: viewModel,
                    isMinimized: isEffectOverlayMinimized,
                    onRequestMinimize: requestEffectOverlayMinimize
                )

            case .decisionInteraction:
                DecisionInteractionOverlay(
                    viewModel: viewModel,
                    isMinimized: isEffectOverlayMinimized,
                    onRequestMinimize: requestEffectOverlayMinimize
                )

            case .counterInteraction:
                CounterCardOverlay(
                    viewModel: viewModel,
                    isMinimized: isEffectOverlayMinimized,
                    onRequestMinimize: requestEffectOverlayMinimize
                )
            }
        }
    }

    private func requestEffectOverlayMinimize() {
        withAnimation(Theme.springAnimation) {
            isEffectOverlayMinimized = true
        }
    }

    private func decisionOverlayTitle(for type: InteractionType) -> String {
        switch type {
        case .soulTraderChoice, .soulTraderViewFaction, .soulTraderViewTokens, .soulTraderSelectMyToken:
            return "靈魂商販互動"
        case .gravediggerChoice, .gravediggerAction:
            return "掘墓人互動"
        case .shapeshifterConfirm:
            return "百變者決策"
        case .confirmReveal:
            return "搗蛋鬼揭示"
        default:
            return "效果互動"
        }
    }

    private func actionResultOverlayIdentity(from type: ActionResultType) -> String {
        switch type {
        case .spyIntel(let targetName, _):
            return "result:spy:\(targetName)"
        case .hermitIntel(let targetName, _, _):
            return "result:hermit:\(targetName)"
        case .intelligence(let targetName, _, _):
            return "result:intelligence:\(targetName)"
        case .revealConfirmation(let title, _):
            return "result:reveal:\(title)"
        case .joninIntel(let targetId, _, _):
            return "result:jonin:\(targetId)"
        case .joninKill(let targetName):
            return "result:joninKill:\(targetName)"
        case .joninSpare(let targetName):
            return "result:joninSpare:\(targetName)"
        case .blindAssassinKill(let targetName):
            return "result:blindAssassin:\(targetName)"
        case .killSuccess(let targetName):
            return "result:killSuccess:\(targetName)"
        case .killCountered(let targetName, let counterPlayerName):
            return "result:killCountered:\(targetName):\(counterPlayerName)"
        case .martyrCounter(let targetName, let attackerName):
            return "result:martyr:\(targetName):\(attackerName)"
        case .reflectorCounter(let targetName, let attackerName):
            return "result:reflector:\(targetName):\(attackerName)"
        case .tricksterEffect(let effect, _):
            return "result:trickster:\(effect.rawValue)"
        case .waitingForOthers:
            return "result:waiting"
        case .alreadyActed:
            return "result:alreadyActed"
        case .noActionNeeded(let subPhase):
            return "result:noAction:\(subPhase.rawValue)"
        case .mastermindVictory(let playerName, let faction):
            return "result:mastermind:\(playerName):\(faction.rawValue)"
        case .counterUsed(let counterType, let targetName, let attackerName):
            return "result:counterUsed:\(counterType.rawValue):\(targetName):\(attackerName)"
        }
    }

    private func actionResultOverlayTitle(from type: ActionResultType) -> String {
        switch type {
        case .spyIntel:
            return "密探偵查"
        case .hermitIntel:
            return "隱士洞察"
        case .intelligence, .revealConfirmation:
            return "情報揭示"
        case .joninIntel:
            return "上忍決策"
        case .joninKill:
            return "上忍擊殺"
        case .joninSpare:
            return "上忍放過"
        case .blindAssassinKill:
            return "盲眼刺客"
        case .killSuccess, .killCountered, .martyrCounter, .reflectorCounter, .counterUsed:
            return "戰鬥結果"
        case .tricksterEffect:
            return "騙徒效果"
        case .waitingForOthers:
            return "等待其他玩家"
        case .alreadyActed:
            return "已完成行動"
        case .noActionNeeded:
            return "本階段無行動"
        case .mastermindVictory:
            return "首腦勝利"
        }
    }
    
    @ViewBuilder
    private var contentView: some View {
        switch viewModel.phase {
        case .waiting:
            WaitingPhaseView()
            
        case .dealing:
            DealingPhaseView()
            
        case .roundIntro:
            RoundIntroView(viewModel: viewModel)
            
        case .factionReveal:
            FactionRevealPhaseView(viewModel: viewModel)
            
        case .drafting:
            DraftView(
                viewModel: draftViewModel,
                allPlayers: viewModel.players,
                submittedPlayerIds: Set(viewModel.progress.completed), // 假設 progress tracking works
                onComplete: nil // View model handles completion via firebase
            )
            
        case .action:
            ActionPhaseView(viewModel: viewModel)
        
        case .reveal:
            RevealView(viewModel: viewModel)
        
        case .scoring:
            ScoringView(viewModel: viewModel)
            
        case .finished:
            FinalVictoryView(viewModel: viewModel, onExit: { onExit?() })
        }
    }
}
