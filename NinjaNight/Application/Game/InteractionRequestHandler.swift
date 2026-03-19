//
//  InteractionRequestHandler.swift
//  NinjaNight
//

import Foundation

// MARK: - InteractionRequestHandler

/// 處理 PendingInteraction 到達時的前置邏輯
/// - 同步部分：回傳 PreprocessResult 供 VM 套用
/// - 非同步部分：掘墓人立即執行邏輯
@MainActor
final class InteractionRequestHandler {

    private let actionExecutionManager: any CardExecutionUseCaseProtocol

    init(actionExecutionManager: any CardExecutionUseCaseProtocol) {
        self.actionExecutionManager = actionExecutionManager
    }

    // MARK: - Synchronous Preprocess

    struct PreprocessResult {
        /// 若互動類型需要載入目標榮譽標記，此欄位非 nil
        var targetHonorTokens: [HonorToken]? = nil
        /// 是否需要觸發掘墓人非同步執行
        var needsGravediggerExecute: Bool = false
    }

    /// 前置處理：解析互動類型，回傳 VM 需套用的狀態變化
    func preprocess(
        _ interaction: PendingInteraction,
        publicPlayers: [String: PublicPlayerData]
    ) -> PreprocessResult {
        var result = PreprocessResult()

        // 靈魂商販查看標記：從 publicPlayers 載入目標榮譽標記
        if interaction.type == .soulTraderViewTokens,
           let targetId = interaction.data?["targetId"] {
            if let targetData = publicPlayers[targetId] {
                result.targetHonorTokens = targetData.honorTokens
                Logger.gameImportant("👻 [SoulTrader] Loaded \(targetData.honorTokens.count) tokens for target \(targetId)")
            } else {
                result.targetHonorTokens = []
                Logger.warning("⚠️ [SoulTrader] No publicPlayer data for target \(targetId)")
            }
        }

        // 掘墓人立即執行：標記需要觸發非同步處理
        if interaction.type == .gravediggerExecute {
            result.needsGravediggerExecute = true
        }

        return result
    }

    // MARK: - Async: Gravedigger Execute

    /// 掘墓人立即執行：插入卡牌佇列後清除 pendingInteraction，推進執行管線
    func handleGravediggerExecute(
        _ interaction: PendingInteraction,
        syncService: any GameSessionGateway,
        subPhase: ActionSubPhase?,
        round: Int,
        advanceToNextCard: () async throws -> Void
    ) async {
        guard let cardTypeStr = interaction.data?["cardType"],
              let cardNumberStr = interaction.data?["cardNumber"],
              let cardNumber = Int(cardNumberStr),
              let cardType = NinjaCardType(rawValue: cardTypeStr),
              let cardIdStr = interaction.data?["cardId"],
              let cardId = UUID(uuidString: cardIdStr) else {
            Logger.error("❌ [Gravedigger] Missing card data for execution")
            return
        }

        let playerId = interaction.fromPlayerId
        let card = NinjaCard(id: cardId, type: cardType, number: cardNumber)

        Logger.gameImportant("⚰️ [Gravedigger] Host processing immediate execution: \(card.type.displayName)#\(card.number)")

        do {
            // 插入到顯示隊列（掘墓人之後）並排入下一張執行
            try await actionExecutionManager.enqueueImmediateExecutionCardAfterCurrent(
                playerId: playerId,
                card: card,
                sourceNote: "掘墓人立即使用"
            )
            Logger.gameImportant("⚰️ [Gravedigger] Enqueued immediate card after gravedigger: \(card.displayText)")

            // 清除 pendingInteraction，透過 advanceToNextCard 走正常執行管線
            let clearState = SyncGameState.action(
                subPhase: subPhase, step: .execution, round: round,
                currentExecution: nil, pendingInteraction: nil
            )
            try await syncService.updateState(clearState)
            try await advanceToNextCard()

            Logger.gameImportant("⚰️ [Gravedigger] Advanced via normal execution pipeline")
        } catch {
            Logger.error("❌ [Gravedigger] Execution failed: \(error)")
        }
    }
}
