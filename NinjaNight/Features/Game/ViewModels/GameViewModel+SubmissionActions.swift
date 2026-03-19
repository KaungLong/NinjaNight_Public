//
//  GameViewModel+SubmissionActions.swift
//  NinjaNight
//
//  GameViewModel 的公開行動提交 API（供 View 呼叫）
//  涵蓋：榮譽標記、階段確認、基本提交、互動提交、目標選擇
//

import Foundation

extension GameViewModel {

    // MARK: - Honor Token Award Overlay

    /// 關閉榮譽標記獲取 overlay
    func dismissTokenAwardOverlay() {
        pendingTokenAwardEvents.removeAll()
    }

    /// 刷新我的榮譽標記列表
    func refreshMyTokens() async {
        guard let syncService else { return }
        if let tokens = await tokenRefreshService.refreshMyTokens(syncService: syncService) {
            myTokens = tokens
        }
    }

    /// 刷新所有玩家的榮譽標記數量
    func refreshPlayerTokenCounts() async {
        guard let syncService else { return }
        if let counts = await tokenRefreshService.refreshPlayerTokenCounts(syncService: syncService) {
            playerTokenCounts = counts
        }
    }

    /// 刷新所有榮譽標記相關數據
    func refreshAllTokenData() async {
        guard let syncService else { return }
        let result = await tokenRefreshService.refreshAllTokenData(syncService: syncService)
        if let tokens = result.myTokens { myTokens = tokens }
        if let counts = result.playerTokenCounts { playerTokenCounts = counts }
    }

    // MARK: - Unified Confirmation

    /// 確認揭示階段結果
    func confirmReveal() {
        submissionService.submitPhaseConfirmation(forPhase: "reveal")
    }

    /// 確認結算結果
    func confirmScoringResult() {
        submissionService.submitPhaseConfirmation(forPhase: "scoring")
    }

    // MARK: - Phase Submissions

    /// 流派確認（玩家看到流派後點擊確認）
    func submitFactionConfirmation() async {
        let playerName = players.first { $0.id == playerId }?.displayName ?? "玩家"
        gameLogService.logFactionConfirmed(playerId: playerId, playerName: playerName)
        submissionService.submitPhaseConfirmation(forPhase: "factionReveal")
    }

    /// 輪抽選擇
    func submitDraftSelection(keptIndex: Int, keptCard: NinjaCard) async {
        await submissionService.submitDraftSelection(keptIndex: keptIndex, keptCard: keptCard)
    }

    /// 行動選擇
    func submitActionSelection(cards: [NinjaCard]) async {
        await submissionService.submitActionSelection(cards: cards)
    }

    /// 目標選擇（直接傳入 targetIds）
    func submitTargetSelection(targetIds: [String]) async {
        hasSubmittedTarget = true
        await submissionService.submitTargetSelection(targetIds: targetIds)
    }

    /// 確認操作
    func submitConfirmation(confirmed: Bool) async {
        await submissionService.submitConfirmation(confirmed: confirmed)
    }

    /// 上忍擊殺決策
    func submitKillDecision(targetId: String, shouldKill: Bool) async {
        await submissionService.submitKillDecision(targetId: targetId, shouldKill: shouldKill)
    }

    /// 跳過行動
    func submitSkip() async {
        await submissionService.submitSkip()
    }

    /// 提交選牌（行動階段）
    func submitCardSelection(cards: [NinjaCard]) async {
        if let remainingHand = await submissionService.submitCardSelection(cards: cards) {
            self.myHand = remainingHand
        }
    }

    /// 獲取我的流派（供 View 調用）
    func getMyFaction() async throws -> PlayerFaction {
        guard let syncService = syncService else {
            throw GameSyncError.dataNotFound
        }
        return try await syncService.getMyFaction()
    }

    // MARK: - Interaction Submissions (Delegated to InteractionHandler)

    /// 搗蛋鬼揭示選擇
    func submitTroublemakerRevealChoice(targetId: String, shouldReveal: Bool) async {
        submissionService.handleResult(await interactionHandler.submitTroublemakerRevealChoice(targetId: targetId, shouldReveal: shouldReveal))
    }

    /// 靈魂商販：選擇查看流派 or 查看標記
    func submitSoulTraderChoice(targetId: String, viewFaction: Bool) async {
        submissionService.handleResult(await interactionHandler.submitSoulTraderChoice(targetId: targetId, viewFaction: viewFaction))
    }

    /// 靈魂商販：確認
    func submitSoulTraderConfirm() async {
        submissionService.handleResult(await interactionHandler.submitSoulTraderConfirm())
    }

    /// 靈魂商販：選擇自己的標記進行交換
    func submitSoulTraderMyTokenSelection(
        myTokenId: String,
        theirTokenId: String?,
        targetId: String,
        isRouteA: Bool
    ) async {
        submissionService.handleResult(await interactionHandler.submitSoulTraderMyTokenSelection(
            myTokenId: myTokenId, theirTokenId: theirTokenId,
            targetId: targetId, isRouteA: isRouteA
        ))
    }

    /// 靈魂商販：選擇對方的標記（路線B）
    func submitSoulTraderTheirTokenSelection(
        theirTokenId: String,
        theirTokenValue: String,
        targetId: String
    ) async {
        submissionService.handleResult(await interactionHandler.submitSoulTraderTheirTokenSelection(
            theirTokenId: theirTokenId, theirTokenValue: theirTokenValue, targetId: targetId
        ))
    }

    /// 掘墓人：選擇卡牌
    func submitGravediggerCardChoice(cardId: String, cardType: String, cardNumber: String) async {
        submissionService.handleResult(await interactionHandler.submitGravediggerCardChoice(
            cardId: cardId, cardType: cardType, cardNumber: cardNumber
        ))
    }

    /// 掘墓人：選擇操作
    func submitGravediggerAction(action: String) async {
        submissionService.handleResult(await interactionHandler.submitGravediggerAction(action: action))
    }

    /// 百變者：確認是否交換
    func submitShapeshifterChoice(shouldSwap: Bool) async {
        submissionService.handleResult(await interactionHandler.submitShapeshifterChoice(shouldSwap: shouldSwap))
    }

    // MARK: - Target Selection (Delegated to CardActionHandler)

    /// 切換目標選擇狀態（支援單選與多選）
    func toggleTarget(_ id: String) {
        let requirement = currentTargetRequirement
        if requirement == .none { return }
        let limit = requirement == .dual ? 2 : 1
        cardActionHandler.setSelectionLimit(limit)
        cardActionHandler.toggleTargetSelection(id)
    }

    /// 提交目標選擇（從 selectedTargetIds 讀取）
    func submitTargetSelection() async {
        guard currentExecution != nil else { return }
        let targetIds = Array(selectedTargetIds)
        if targetIds.isEmpty { return }

        let requirement = currentTargetRequirement
        if requirement == .dual && targetIds.count < 2 {
            Logger.gameImportant("⚠️ 需要選擇兩個目標")
            return
        }

        let limit = requirement == .dual ? 2 : 1
        cardActionHandler.setSelectionLimit(limit)
        hasSubmittedTarget = true

        let result = await cardActionHandler.submitTargetSelection(targetIds: targetIds)
        switch result {
        case .failure(let error):
            handleError(error)
            hasSubmittedTarget = false
        case .success:
            await MainActor.run { self.selectedTargetIds.removeAll() }
        case .pending:
            break
        }
    }

    /// 提交反應（使用反制牌或放棄）
    func submitReaction(card: NinjaCard?) async {
        if let card = card {
            await submitCounterResponse(.useCounter(card))
        } else {
            await submitCounterResponse(.decline)
        }
    }

    /// 提交反制回應
    func submitCounterResponse(_ response: CounterResponse) async {
        submissionService.handleResult(await interactionHandler.submitCounterResponse(response))
    }

    /// 攻擊者確認還施僧反擊
    func submitReflectorConfirm() async {
        submissionService.handleResult(await interactionHandler.submitReflectorConfirm())
    }

    // MARK: - Host: Spy Effect

    /// 處理密探目標選擇（Host 執行）
    func executeSpyEffect(targetId: String) async {
        guard isHost, let syncService = syncService else { return }
        await hostPhaseCoordinator.executeSpyEffect(targetId: targetId, syncService: syncService, round: round, players: players)
    }

    // MARK: - Error Handling

    /// 統一錯誤處理：記錄日誌 + 設定 UI 錯誤訊息
    func handleError(_ error: Error) {
        Logger.error("❌ [GameVM] \(error.localizedDescription)")
        errorMessage = error.localizedDescription
    }
}
