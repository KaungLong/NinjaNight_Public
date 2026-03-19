//
//  GameStateApplicator.swift
//  NinjaNight
//

import Foundation

// MARK: - GameStateSnapshot

/// handleStateChange 呼叫前的 VM 當前狀態快照（純資料，供 diff 計算用）
struct GameStateSnapshot {
    let phase: GamePhase
    let subPhase: ActionSubPhase?
    let step: ActionStep?
    let round: Int
    let currentExecution: CurrentExecution?
    let revealedInfo: RevealedInfo?
    let effectAnnouncement: EffectAnnouncement?
    let isHost: Bool
    let localPlayerId: String
    let currentPlayerName: String
    let roundParticipationStates: [String: RoundParticipationState]
    let allPlayerIds: [String]
}

// MARK: - StateApplicationResult

/// apply() 回傳的全量結果，供 VM 套用至各 @Published 屬性
struct StateApplicationResult {

    // MARK: 直接套用的狀態欄位
    let phase: GamePhase
    let subPhase: ActionSubPhase?
    let step: ActionStep?
    let round: Int
    let currentExecution: CurrentExecution?
    let revealedInfo: RevealedInfo?
    let pendingInteraction: PendingInteraction?
    /// nil = announcementId 未變，不需更新；.some(nil) = 清除；.some(value) = 設新值
    let effectAnnouncementUpdate: EffectAnnouncement??
    let roundResult: RoundResult?
    let finalWinners: [String]?
    let roundParticipationStates: [String: RoundParticipationState]

    // MARK: 衍生旗標
    let resetSubmittedTarget: Bool
    /// revealedInfo 新出現 → 延遲 0.3s 後啟用確認按鈕（防手勢穿透）
    let scheduleRevealConfirmationEnable: Bool
    /// revealedInfo 已消失 → 立即停用確認按鈕
    let disableRevealConfirmation: Bool
    /// 階段或子階段變化 → 清除卡牌 / 目標選取狀態
    let clearSelections: Bool
    let phaseChanged: Bool
    let oldPhase: GamePhase
    /// 非階段變化情境下，state 要求顯示勝利檢查彈窗
    let showVictoryCheck: Bool

    // MARK: 榮譽標記事件
    let martyrTokenEvent: HonorTokenAwardEvent?
    let drawnTokens: [String: HonorToken]?
    let drawnTokenAwardEvent: HonorTokenAwardEvent?

    // MARK: 互動路由
    /// 非 nil 時，VM 應呼叫 handleInteractionRequest(_:)
    let interactionToHandle: PendingInteraction?
}

// MARK: - GameStateApplicator

/// 計算 SyncGameState 到本地屬性的差分，回傳 StateApplicationResult 供 VM 套用
/// 純同步邏輯，不直接修改 @Published 屬性
@MainActor
final class GameStateApplicator {

    private let tokenAwardHandler: HonorTokenAwardHandler

    init(tokenAwardHandler: HonorTokenAwardHandler) {
        self.tokenAwardHandler = tokenAwardHandler
    }

    func apply(newState: SyncGameState, current: GameStateSnapshot) -> StateApplicationResult {

        // MARK: Round change log
        if current.round != newState.round {
            Logger.gameImportant("🔄 Round updated: \(current.round) -> \(newState.round)")
        }

        // MARK: currentExecution diff → hasSubmittedTarget reset
        let resetSubmittedTarget =
            current.currentExecution?.playerId != newState.currentExecution?.playerId
            || current.currentExecution?.cardNumber != newState.currentExecution?.cardNumber

        // MARK: revealedInfo diff → 確認按鈕延遲邏輯
        let scheduleRevealConfirmationEnable = current.revealedInfo == nil && newState.revealedInfo != nil
        let disableRevealConfirmation = newState.revealedInfo == nil

        // MARK: effectAnnouncement dedup（announcementId 不變不更新）
        let newAnnouncement = newState.effectAnnouncement
        let effectAnnouncementUpdate: EffectAnnouncement??
        if newAnnouncement?.announcementId != current.effectAnnouncement?.announcementId {
            effectAnnouncementUpdate = .some(newAnnouncement)   // .some(.some(x)) 或 .some(nil)
        } else {
            effectAnnouncementUpdate = nil                       // nil = 不更新
        }

        // MARK: participationStates merge（向後相容：缺值視為 active）
        let incoming = newState.roundParticipation ?? [:]
        let mergedStates = RoundParticipationPolicy.normalize(incoming, allPlayerIds: current.allPlayerIds)

        // MARK: Step change log
        if current.step != newState.step {
            Logger.gameImportant("📍 Step changed: \(String(describing: current.step)) → \(String(describing: newState.step))")
        }

        // MARK: Phase / subPhase diff flags
        let phaseChanged = current.phase != newState.phase
        let clearSelections = phaseChanged || current.subPhase != newState.subPhase
        let showVictoryCheck = !phaseChanged && (newState.showVictoryCheck == true)

        // MARK: Token award events（委託給已存在的 HonorTokenAwardHandler）
        let martyrEvent = tokenAwardHandler.handleMartyrTokenAward(
            newState, localPlayerId: current.localPlayerId
        )
        let drawnResult = tokenAwardHandler.handleDrawnTokens(
            newState,
            localPlayerId: current.localPlayerId,
            localPlayerName: current.currentPlayerName
        )

        // MARK: Interaction routing
        var interactionToHandle: PendingInteraction? = nil
        if let interaction = newState.pendingInteraction, interaction.status == .waiting {
            let shouldHandle: Bool
            switch interaction.type.routingTarget {
            case .host:
                shouldHandle = current.isHost
            case .designatedPlayer:
                shouldHandle = interaction.toPlayerId == current.localPlayerId
            }
            if shouldHandle { interactionToHandle = interaction }
        }

        return StateApplicationResult(
            phase: newState.phase,
            subPhase: newState.subPhase,
            step: newState.step,
            round: newState.round,
            currentExecution: newState.currentExecution,
            revealedInfo: newState.revealedInfo,
            pendingInteraction: newState.pendingInteraction,
            effectAnnouncementUpdate: effectAnnouncementUpdate,
            roundResult: newState.roundResult,
            finalWinners: newState.finalWinners,
            roundParticipationStates: mergedStates,
            resetSubmittedTarget: resetSubmittedTarget,
            scheduleRevealConfirmationEnable: scheduleRevealConfirmationEnable,
            disableRevealConfirmation: disableRevealConfirmation,
            clearSelections: clearSelections,
            phaseChanged: phaseChanged,
            oldPhase: current.phase,
            showVictoryCheck: showVictoryCheck,
            martyrTokenEvent: martyrEvent,
            drawnTokens: drawnResult.drawnTokens,
            drawnTokenAwardEvent: drawnResult.awardEvent,
            interactionToHandle: interactionToHandle
        )
    }
}
