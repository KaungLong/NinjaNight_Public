//
//  PhaseTransitionCoordinator.swift
//  NinjaNight
//
//  Phase 7 重構 - 階段轉換協調器
//  負責處理階段完成後的轉換邏輯、Draft 流程、勝利檢查等
//

import Foundation

// MARK: - PhaseTransitionCoordinatorDelegate

/// PhaseTransitionCoordinator 委派協議
@MainActor
protocol PhaseTransitionCoordinatorDelegate: AnyObject {
    func transitionCoordinator(_ coordinator: PhaseTransitionCoordinator, didCompleteWithError error: Error?)
}

// MARK: - PhaseTransitionCoordinator

/// 階段轉換協調器
/// 負責處理階段完成後的轉換邏輯
@MainActor
final class PhaseTransitionCoordinator: PhaseTransitionUseCaseProtocol {

    // MARK: - Properties

    private weak var context: HandlerContext?
    private weak var delegate: PhaseTransitionCoordinatorDelegate?

    // MARK: - Initialization

    init() {}

    // MARK: - Setup

    func setContext(_ context: HandlerContext) {
        self.context = context
    }

    func setDelegate(_ delegate: PhaseTransitionCoordinatorDelegate) {
        self.delegate = delegate
    }

    // MARK: - Convenience Accessors

    private var syncService: (any GameSessionGateway)? { context?.syncService }
    private var phase: GamePhase { context?.phase ?? .waiting }
    private var step: ActionStep? { context?.step }
    private var subPhase: ActionSubPhase? { context?.subPhase }
    private var round: Int { context?.round ?? 0 }
    private var isHost: Bool { context?.isHost ?? false }
    private var allPlayers: [Player] { context?.players ?? [] }
    private var roundParticipantPlayers: [Player] { context?.roundParticipantPlayers ?? allPlayers }

    // MARK: - Phase Completion Handling

    /// 等待 onPhaseStart 完成，防止 Race Condition
    private func waitForPhaseStartCompletion(
        executingPhases: Set<GamePhase>,
        currentPhase: GamePhase
    ) async throws {
        var waitCount = 0
        while executingPhases.contains(currentPhase) && waitCount < 50 {
            Logger.game("⏳ Waiting for onPhaseStart to complete...")
            try await Task.sleep(nanoseconds: 100_000_000) // 0.1 秒
            waitCount += 1
        }
        if waitCount > 0 {
            Logger.game("✅ onPhaseStart completed after \(waitCount * 100)ms")
        }
    }

    /// 處理所有玩家完成當前階段
    func handleAllPlayersCompleted(
        executingPhases: Set<GamePhase>,
        submissionCache: [String: GameSubmission],
        submissionCacheUpdater: @escaping () -> Void,
        processedExecutionKeyUpdater: @escaping (String?) -> Void,
        startExecution: @escaping (ActionSubPhase) async throws -> Void,
        advanceToNextCard: @escaping () async throws -> Void
    ) async {
        Logger.gameImportant("✅ All players completed")

        guard isHost, let syncService = syncService else { return }

        do {
            // 🔧 等待 onPhaseStart 完成後才執行 onPhaseEnd
            try await waitForPhaseStartCompletion(
                executingPhases: executingPhases,
                currentPhase: phase
            )

            // 優先使用階段處理器
            if let handler = context?.getCurrentPhaseHandler(),
               let phaseContext = context?.makePhaseContext() {
                if let nextState = try await handler.onPhaseEnd(context: phaseContext) {
                    // 清除緩存（階段處理器已處理完畢）
                    submissionCacheUpdater()
                    try await syncService.updateState(nextState)
                    // Mock 玩家會由 progress 更新自動觸發
                    return
                }
            }

            // 沒有處理器的階段，使用原邏輯
            switch phase {

            case .drafting:
                // 使用 step 判斷輪抽階段（第一輪傳牌 vs 第二輪收牌）
                if step == .draft1 || step == nil {
                    // 第一輪結束：收集選擇、計算傳牌、更新每個玩家的第二輪手牌
                    Logger.gameImportant("📍 Draft round 1 complete, processing pass cards...")
                    try await processDraftRound1Completion(
                        syncService: syncService,
                        submissionCache: submissionCache,
                        submissionCacheUpdater: submissionCacheUpdater
                    )

                } else {
                    // 第二輪結束：收集選擇、更新最終手牌（每人 2 張）、進入行動階段
                    Logger.gameImportant("📍 Draft round 2 complete, finalizing hands...")
                    try await processDraftRound2Completion(
                        syncService: syncService,
                        submissionCache: submissionCache,
                        submissionCacheUpdater: submissionCacheUpdater,
                        processedExecutionKeyUpdater: processedExecutionKeyUpdater
                    )
                }

            case .action:
                guard let currentSubPhase = subPhase else { break }
                try await handleActionStepCompletion(
                    subPhase: currentSubPhase,
                    startExecution: startExecution,
                    advanceToNextCard: advanceToNextCard
                )

            default:
                break
            }

            // Mock 玩家會由 progress 更新自動觸發
        } catch {
            Logger.error("❌ Failed to advance phase: \(error)")
            delegate?.transitionCoordinator(self, didCompleteWithError: error)
        }
    }

    // MARK: - Action Step Handling

    /// 處理行動階段的 step 完成（選牌 → 開始執行，執行 → 下一張牌）
    private func handleActionStepCompletion(
        subPhase: ActionSubPhase,
        startExecution: @escaping (ActionSubPhase) async throws -> Void,
        advanceToNextCard: @escaping () async throws -> Void
    ) async throws {
        switch step {
        case .cardSelection, nil:
            Logger.gameImportant("📍 Card selection complete for \(subPhase.displayName)")
            try await startExecution(subPhase)

        case .execution:
            Logger.gameImportant("📍 Confirm reveal complete, advancing...")
            try await advanceToNextCard()

        case .draft1, .draft2:
            Logger.warning("⚠️ Unexpected draft step \(String(describing: step)) in action phase")
            break

        @unknown default:
            break
        }
    }

    // MARK: - Draft Processing

    /// 第一輪輪抽完成：收集選擇、計算傳牌、更新第二輪手牌
    private func processDraftRound1Completion(
        syncService: any GameSessionGateway,
        submissionCache: [String: GameSubmission],
        submissionCacheUpdater: @escaping () -> Void
    ) async throws {
        // 1. 從緩存獲取所有玩家的選擇（不再讀取 Firebase）
        let selections = extractDraftSelections(from: submissionCache)
        Logger.gameImportant("📋 Got \(selections.count) draft selections from cache: \(selections.keys.joined(separator: ", "))")

        // 2. 收集每位玩家的保留牌和傳牌
        let (keptCards, passCards) = try await collectKeptAndPassCards(
            selections: selections, syncService: syncService
        )

        // 3. 計算第二輪手牌（上家傳來的牌，環狀：index-1 → index）
        for (index, player) in roundParticipantPlayers.enumerated() {
            let prevPlayer = roundParticipantPlayers[(index - 1 + roundParticipantPlayers.count) % roundParticipantPlayers.count]
            let incomingCards = passCards[prevPlayer.id] ?? []
            Logger.gameImportant("📤 Player \(player.id) R2 gets \(incomingCards.count) cards from \(prevPlayer.id)")
            try await syncService.updatePlayerHand(player.id, cards: incomingCards)
        }

        // 4. 保存每個玩家第一輪保留的牌
        for (playerId, keptCard) in keptCards {
            try await syncService.saveKeptCard(playerId, card: keptCard, round: round)
        }

        // 5. 清除提交和緩存，設置第二輪
        submissionCacheUpdater()
        for player in roundParticipantPlayers {
            try await syncService.clearSubmission(player.id)
        }

        try await syncService.updateProgress(.requiringAll(roundParticipantPlayers))

        var state = SyncGameState.drafting(step: .draft2, round: round)
        state.roundParticipation = syncService.currentState?.roundParticipation
        try await syncService.updateState(state)
    }

    /// 第二輪輪抽完成：更新最終手牌（每人 2 張），進入行動階段
    private func processDraftRound2Completion(
        syncService: any GameSessionGateway,
        submissionCache: [String: GameSubmission],
        submissionCacheUpdater: @escaping () -> Void,
        processedExecutionKeyUpdater: @escaping (String?) -> Void
    ) async throws {
        // 1. 從緩存獲取所有玩家的選擇（不從 Firebase 讀取，因為 onPhaseEnd 已清除）
        let selections = extractDraftSelections(from: submissionCache)
        Logger.gameImportant("📋 Got \(selections.count) R2 draft selections from cache: \(selections.keys.joined(separator: ", "))")

        // 2. 收集 R2 棄牌並更新最終手牌
        var discardedCards: [NinjaCard] = []
        let alivePlayers = roundParticipantPlayers.filter { $0.isAlive }

        for player in roundParticipantPlayers {
            let result = try await buildPlayerFinalHand(
                player: player, selections: selections, syncService: syncService
            )
            try await syncService.updatePlayerHand(player.id, cards: result.finalHand)
            discardedCards.append(contentsOf: result.discards)
            Logger.game("📤 Player \(player.id) final hand: \(result.finalHand.count) cards")
        }

        // 3. 將棄牌寫入 Firebase（掘墓人用）
        if !discardedCards.isEmpty {
            try await syncService.addToDiscardPile(discardedCards)
            Logger.gameImportant("🗑️ Added \(discardedCards.count) cards to discard pile from draft")
        }

        // 4. 清除緩存和保留牌記錄
        submissionCacheUpdater()
        for player in roundParticipantPlayers {
            try await syncService.clearKeptCards(player.id)
        }

        // 5. 進入行動階段
        // 只有存活玩家需要提交選牌結果
        let newProgress = GameProgress.requiringAll(alivePlayers)
        try await syncService.updateProgress(newProgress)

        // 🔧 重置 processedExecutionKey，避免跨回合同一張牌被視為重複
        processedExecutionKeyUpdater(nil)

        var state = SyncGameState.action(subPhase: .spy, step: .cardSelection, round: round)
        state.roundParticipation = syncService.currentState?.roundParticipation
        try await syncService.updateState(state)

        Logger.gameImportant("🎯 Entering action phase - spy sub-phase")
    }

    // MARK: - Victory Check & Round Transition

    /// 勝利檢查彈窗結束後的處理（僅 Host 觸發）
    func proceedAfterVictoryCheck(
        finalWinners: [String]?,
        showVictoryCheckPopupUpdater: @escaping (Bool) -> Void
    ) async throws {
        guard isHost, let syncService = syncService else { return }

        showVictoryCheckPopupUpdater(false)

        if let winners = finalWinners, !winners.isEmpty {
            // 有勝利者 -> 進入結束階段
            var state = SyncGameState.finished(winners: winners, round: round)
            state.roundParticipation = syncService.currentState?.roundParticipation
            try await syncService.updateState(state)
        } else {
            // 無勝利者 -> 進入下一輪
            let nextRound = round + 1
            var state = SyncGameState.roundIntro(round: nextRound)
            let existing = syncService.currentState?.roundParticipation ?? [:]
            state.roundParticipation = buildNextRoundParticipationMap(
                from: existing,
                allPlayers: allPlayers
            )
            try await syncService.updateState(state)
        }
    }

    /// 輪數顯示階段倒數結束（僅 Host 觸發）
    func roundIntroTimeUp() async throws {
        guard isHost, phase == .roundIntro, let syncService = syncService else { return }

        Logger.gameImportant("⏰ Round intro timer up, advancing to factionReveal")
        let state = SyncGameState.factionReveal(round: round)
        try await syncService.updateState(state)
    }

    // MARK: - Helper Methods

    /// 從提交緩存中提取 Draft 選擇數據
    private func extractDraftSelections(from cache: [String: GameSubmission]) -> [String: SubmissionData.DraftData] {
        var selections: [String: SubmissionData.DraftData] = [:]
        for (playerId, submission) in cache {
            if case .draft(let draftData) = submission.data {
                selections[playerId] = draftData
            }
        }
        return selections
    }

    /// 收集每位玩家的保留牌和要傳給下家的牌
    private func collectKeptAndPassCards(
        selections: [String: SubmissionData.DraftData],
        syncService: any GameSessionGateway
    ) async throws -> (kept: [String: NinjaCard], pass: [String: [NinjaCard]]) {
        var keptCards: [String: NinjaCard] = [:]
        var passCards: [String: [NinjaCard]] = [:]

        for player in roundParticipantPlayers {
            let hand = try await syncService.getPlayerHandForHost(player.id)
            Logger.gameImportant("🃏 Player \(player.id) has \(hand.count) cards")

            guard let selection = selections[player.id] else {
                Logger.error("❌ No selection found for \(player.id)")
                continue
            }

            let keptIndex = selection.keptCardIndex
            guard keptIndex < hand.count else {
                Logger.error("❌ keptIndex \(keptIndex) >= hand.count \(hand.count)")
                continue
            }

            keptCards[player.id] = hand[keptIndex]
            var toPass = hand
            toPass.remove(at: keptIndex)
            passCards[player.id] = toPass
            Logger.gameImportant("🎯 Player \(player.id) kept index \(keptIndex), passes \(toPass.count) cards")
        }

        return (keptCards, passCards)
    }

    /// 計算單個玩家的 R2 最終手牌和棄牌
    private func buildPlayerFinalHand(
        player: Player,
        selections: [String: SubmissionData.DraftData],
        syncService: any GameSessionGateway
    ) async throws -> (finalHand: [NinjaCard], discards: [NinjaCard]) {
        // Debug: hostSkipsDraft 覆寫
        if GameSetupHelper.hostSkipsDraft,
           player.id == roundParticipantPlayers.first?.id {
            let hand = GameSetupHelper.resolvedHostPreAssignedCards(limit: 2)
            if !hand.isEmpty {
                Logger.gameImportant("🎯 [Debug] Host final hand set to pre-assigned: \(hand.map { "\($0.type.displayName)#\($0.number)" })")
                return (hand, [])
            }
        }
        
        // 舊設定 fallback（只存了類型，編號固定採 1）
        if GameSetupHelper.hostSkipsDraft,
           player.id == roundParticipantPlayers.first?.id,
           let preAssignedTypes = GameSetupHelper.hostPreAssignedCardTypes,
           !preAssignedTypes.isEmpty {
            let hand = preAssignedTypes.prefix(2).map { NinjaCard(type: $0, number: 1) }
            Logger.gameImportant("🎯 [Debug] Host final hand set to legacy pre-assigned: \(hand.map { $0.type.displayName })")
            return (hand, [])
        }

        let incomingHand = try await syncService.getPlayerHandForHost(player.id)
        var discards: [NinjaCard] = []
        var round2Kept: NinjaCard?

        if let selection = selections[player.id] {
            let keptIndex = selection.keptCardIndex
            // 收集棄牌
            for (index, card) in incomingHand.enumerated() where index != keptIndex {
                discards.append(card)
            }
            // R2 保留牌
            if keptIndex < incomingHand.count {
                round2Kept = incomingHand[keptIndex]
            }
        }

        let round1Kept = try await syncService.getKeptCard(player.id, round: round)

        var finalHand: [NinjaCard] = []
        if let r1 = round1Kept { finalHand.append(r1) }
        if let r2 = round2Kept { finalHand.append(r2) }

        return (finalHand, discards)
    }

    /// 獲取當前遊戲的流派設置數量
    func getFactionCounts() -> (lotus: Int, crane: Int, ronin: Int) {
        let count = roundParticipantPlayers.count
        let ronin = count % 2 == 1 ? 1 : 0
        let perFaction = (count - ronin) / 2
        return (lotus: perFaction, crane: perFaction, ronin: ronin)
    }

    /// 獲取擁有特定卡牌的玩家（TODO: 實作）
    func getPlayersWithCard(_ cardType: NinjaCardType) -> [String] {
        // TODO: 從 Firebase 讀取每個玩家的手牌
        // 暫時返回所有玩家
        return roundParticipantPlayers.map { $0.id }
    }

    /// 回合邊界更新玩家參與狀態（接管 -> 隔離 -> 重入）
    private func buildNextRoundParticipationMap(
        from current: [String: RoundParticipationState],
        allPlayers: [Player]
    ) -> [String: RoundParticipationState] {
        RoundParticipationPolicy.buildNextRoundMap(
            from: current,
            allPlayerIds: allPlayers.map(\.id)
        )
    }
}
