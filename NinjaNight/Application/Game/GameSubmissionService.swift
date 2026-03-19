//
//  GameSubmissionService.swift
//  NinjaNight
//

import Foundation

// MARK: - GameSubmissionService

/// 封裝玩家提交操作的統一邏輯（submitToFirebase 與各 submit* 方法）
@MainActor
final class GameSubmissionService {

    private weak var context: HandlerContext?

    /// 錯誤回調：由 VM 設定，將錯誤轉發至 errorMessage
    var onError: (@MainActor @Sendable (Error) -> Void)?

    func setContext(_ context: HandlerContext) {
        self.context = context
    }

    // MARK: - Submit Methods

    /// 提交選牌（行動階段）
    /// - Returns: 剩餘手牌（供 VM 更新 myHand）；cards 為空或無 syncService 時為 nil
    func submitCardSelection(cards: [NinjaCard]) async -> [NinjaCard]? {
        let data = SubmissionData.cardSelection(.init(cards: cards, skipped: cards.isEmpty))
        await submitToFirebase(
            type: .cardSelection,
            data: data,
            log: cards.isEmpty
                ? "Card selection - skipped"
                : "Card selection - \(cards.map { $0.displayText }.joined(separator: ", "))"
        )

        // 選牌確認時就移除手牌（規則：被隱士查看時不應看到已選出的牌）
        guard !cards.isEmpty, let context = context else { return nil }
        let remainingHand = context.myHand.filter { handCard in
            !cards.contains(where: { $0.id == handCard.id })
        }

        // Host 更新 Firebase（非 Host 由 Host 在 startExecution 時處理）
        if context.isHost {
            try? await context.syncService?.updatePlayerHand(context.playerId, cards: remainingHand)
        }

        Logger.gameImportant("🗑️ Removed \(cards.count) cards on selection, remaining: \(remainingHand.count)")
        return remainingHand
    }

    /// 輪抽選擇
    func submitDraftSelection(keptIndex: Int, keptCard: NinjaCard) async {
        let data = SubmissionData.draft(.init(
            round: context?.round ?? 0,
            keptCardIndex: keptIndex,
            keptCard: .init(type: keptCard.type.rawValue, number: keptCard.number)
        ))
        await submitToFirebase(type: .draftSelection, data: data, log: "Draft selection submitted")
    }

    /// 行動選擇
    func submitActionSelection(cards: [NinjaCard]) async {
        let data = SubmissionData.action(.init(
            selectedCards: cards.map { .init(type: $0.type.rawValue, number: $0.number) }
        ))
        await submitToFirebase(type: .actionSelection, data: data, log: "Action selection submitted")
    }

    /// 目標選擇
    func submitTargetSelection(targetIds: [String]) async {
        let data = SubmissionData.target(.init(targetIds: targetIds))
        await submitToFirebase(type: .targetSelection, data: data, log: "Target selection submitted: \(targetIds)")
    }

    /// 確認操作
    func submitConfirmation(confirmed: Bool) async {
        let data = SubmissionData.confirm(confirmed: confirmed)
        await submitToFirebase(type: .confirmation, data: data, log: "Confirmation submitted: \(confirmed)")
    }

    /// 上忍擊殺決策
    func submitKillDecision(targetId: String, shouldKill: Bool) async {
        let data = SubmissionData.killDecision(SubmissionData.KillDecisionData(
            shouldKill: shouldKill,
            targetId: targetId
        ))
        await submitToFirebase(
            type: .killDecision,
            data: data,
            log: "Kill decision submitted: shouldKill=\(shouldKill), target=\(targetId)"
        )
    }

    /// 跳過行動
    func submitSkip() async {
        await submitToFirebase(type: .skip, data: .skip, log: "Skip submitted")
    }

    /// 統一的階段確認提交（非 async：內部 Task 包裝，供 View 同步呼叫）
    func submitPhaseConfirmation(forPhase phaseName: String = "") {
        Task {
            let logPhase = phaseName.isEmpty ? (context?.phase.rawValue ?? "unknown") : phaseName
            await submitToFirebase(
                type: .confirmation,
                data: .confirm(confirmed: true),
                log: "Submitted \(logPhase) confirmation"
            )
        }
    }

    // MARK: - Result Helper

    /// 統一處理 HandlerResult，將失敗訊息轉發至 onError
    @discardableResult
    func handleResult<T>(_ result: HandlerResult<T>) -> T? {
        switch result {
        case .success(let value):
            return value
        case .failure(let error):
            handleError(error)
            return nil
        case .pending(let reason):
            Logger.info("⏳ [GameVM] Pending: \(reason)")
            return nil
        }
    }

    // MARK: - Private

    private func submitToFirebase(
        type: SubmissionType,
        data: SubmissionData,
        log: String
    ) async {
        guard let context = context, let syncService = context.syncService else { return }
        guard context.canCurrentPlayerSubmit else {
            Logger.warning("⚠️ [Submission] Blocked in observer mode: \(type)")
            return
        }
        do {
            let submission = GameSubmission(playerId: context.playerId, type: type, data: data)
            try await syncService.submitAction(submission)
            Logger.gameImportant("📤 \(log)")
        } catch {
            handleError(error)
        }
    }

    private func handleError(_ error: Error) {
        Logger.error("❌ [GameVM] \(error.localizedDescription)")
        onError?(error)
    }
}
