//
//  InteractionHandler.swift
//  NinjaNight
//
//  GameViewModel 拆分 - 負責反制牌互動和玩家間互動
//

import Foundation
import Combine

// MARK: - CounterResponse

/// 反制回應類型
enum CounterResponse {
    case useCounter(NinjaCard)  // 使用指定反制牌
    case decline                 // 放棄使用（有反制牌但選擇不用）
    case confirmDeath            // 確認死亡（無反制牌）
}

// MARK: - InteractionHandlerDelegate

/// InteractionHandler 委派協議
@MainActor
protocol InteractionHandlerDelegate: AnyObject {
    func interactionHandler(_ handler: InteractionHandler, didCompleteWithError error: Error?)
    func interactionHandler(_ handler: InteractionHandler, didReceiveInteraction interaction: PendingInteraction)
    func interactionHandler(_ handler: InteractionHandler, didClearInteraction type: InteractionType)
    func interactionHandler(_ handler: InteractionHandler, didUpdateTargetHonorTokens tokens: [HonorToken])
}

// MARK: - InteractionHandler

/// 互動處理器
/// 負責反制牌互動、靈魂商販、掘墓人等玩家間互動
@MainActor
final class InteractionHandler: ObservableObject {
    
    // MARK: - Properties

    private weak var context: HandlerContext?
    private weak var delegate: InteractionHandlerDelegate?
    private var cancellables = Set<AnyCancellable>()
    private let interactionRequestHandler: InteractionRequestHandler
    
    // MARK: - Published State
    
    /// 當前待處理的互動
    @Published var currentInteraction: PendingInteraction?
    
    /// 是否正在處理互動
    @Published var isProcessing: Bool = false
    
    // MARK: - Initialization

    init(actionExecutionManager: any CardExecutionUseCaseProtocol) {
        self.interactionRequestHandler = InteractionRequestHandler(actionExecutionManager: actionExecutionManager)
    }
    
    // MARK: - Setup
    
    func setContext(_ context: HandlerContext) {
        self.context = context
    }
    
    func setDelegate(_ delegate: InteractionHandlerDelegate) {
        self.delegate = delegate
    }
    
    // MARK: - Convenience Accessors
    
    private var syncService: (any GameSessionGateway)? { context?.syncService }
    private var playerId: String { context?.playerId ?? "" }
    private var pendingInteraction: PendingInteraction? { context?.pendingInteraction }
    
    // MARK: - Counter Card Response

    /// 提交反制回應
    func submitCounterResponse(_ response: CounterResponse) async -> HandlerResult<Void> {
        let (accept, data) = counterResponseData(response)
        return await submitInteractionReaction(
            expectedTypes: [.counterAttack],
            name: "Counter response (\(response))",
            accept: accept,
            data: data
        )
    }

    /// 將 CounterResponse 轉換為 (accept, data)
    private func counterResponseData(_ response: CounterResponse) -> (Bool, [String: String]) {
        switch response {
        case .useCounter(let card):
            return (true, ["counterType": card.type.rawValue, "cardId": card.id.uuidString])
        case .decline:
            return (false, ["reason": "declined"])
        case .confirmDeath:
            return (false, ["reason": "no_counter"])
        }
    }
    
    /// 使用反制牌或放棄
    func respondToCounterAttack(with card: NinjaCard?) async -> HandlerResult<Void> {
        if let card = card {
            return await submitCounterResponse(.useCounter(card))
        } else {
            return await submitCounterResponse(.decline)
        }
    }
    
    /// 確認死亡（無反制牌可用）
    func confirmDeath() async -> HandlerResult<Void> {
        return await submitCounterResponse(.confirmDeath)
    }
    
    // MARK: - Reflector Response

    /// 攻擊者確認還施僧反擊（攻擊者死亡）
    func submitReflectorConfirm() async -> HandlerResult<Void> {
        guard pendingInteraction?.type == .reflectorNotify else {
            Logger.error("❌ [InteractionHandler] No reflectorNotify interaction pending")
            return .failure(GameError.invalidAction)
        }
        guard let syncService = syncService else { return .failure(GameError.syncError) }

        isProcessing = true
        defer { isProcessing = false }

        do {
            try await syncService.killPlayer(playerId)
            try await syncService.setPendingInteraction(nil)

            Logger.gameImportant("💀 [InteractionHandler] Attacker died from Reflector")
            delegate?.interactionHandler(self, didClearInteraction: .reflectorNotify)
            delegate?.interactionHandler(self, didCompleteWithError: nil)
            return .success(())
        } catch {
            Logger.error("❌ [InteractionHandler] Failed to confirm reflector: \(error)")
            delegate?.interactionHandler(self, didCompleteWithError: error)
            return .failure(error)
        }
    }
    
    // MARK: - Soul Trader Interactions
    
    /// 靈魂商販：選擇查看流派 or 查看標記
    func submitSoulTraderChoice(targetId: String, viewFaction: Bool) async -> HandlerResult<Void> {
        Logger.gameImportant("👻 [InteractionHandler] Submitting choice: \(viewFaction ? "查看流派" : "查看標記")")
        return await submitInteractionReaction(
            expectedTypes: [.soulTraderChoice],
            name: "Soul Trader choice",
            accept: viewFaction,
            data: ["targetId": targetId, "choice": viewFaction ? "faction" : "tokens"]
        )
    }

    /// 靈魂商販：確認（無法交換時）
    func submitSoulTraderConfirm() async -> HandlerResult<Void> {
        Logger.gameImportant("👻 [InteractionHandler] Submitting confirm (no exchange)")
        return await submitInteractionReaction(
            expectedTypes: [.soulTraderViewFaction, .soulTraderViewTokens],
            name: "Soul Trader confirm",
            accept: false,
            data: ["action": "confirm_only"]
        )
    }

    /// 靈魂商販：選擇自己的標記進行交換
    func submitSoulTraderMyTokenSelection(
        myTokenId: String,
        theirTokenId: String?,
        targetId: String,
        isRouteA: Bool
    ) async -> HandlerResult<Void> {
        Logger.gameImportant("👻 [InteractionHandler] Submitting my token selection: \(myTokenId), route=\(isRouteA ? "A" : "B")")
        var data: [String: String] = [
            "myTokenId": myTokenId,
            "targetId": targetId,
            "route": isRouteA ? "A" : "B"
        ]
        if let theirId = theirTokenId {
            data["theirTokenId"] = theirId
        }
        return await submitInteractionReaction(
            expectedTypes: nil,
            name: "My token selection",
            accept: true,
            data: data
        )
    }

    /// 靈魂商販：選擇對方的標記（路線B）
    func submitSoulTraderTheirTokenSelection(
        theirTokenId: String,
        theirTokenValue: String,
        targetId: String
    ) async -> HandlerResult<Void> {
        Logger.gameImportant("👻 [InteractionHandler] Submitting their token selection: \(theirTokenId)")
        return await submitInteractionReaction(
            expectedTypes: nil,
            name: "Their token selection",
            accept: true,
            data: [
                "theirTokenId": theirTokenId,
                "theirTokenValue": theirTokenValue,
                "targetId": targetId,
                "route": "B"
            ]
        )
    }

    // MARK: - Gravedigger Interactions

    /// 掘墓人：選擇卡牌
    func submitGravediggerCardChoice(cardId: String, cardType: String, cardNumber: String) async -> HandlerResult<Void> {
        Logger.gameImportant("⚰️ [InteractionHandler] Submitting card choice: \(cardType)#\(cardNumber)")
        return await submitInteractionReaction(
            expectedTypes: [.gravediggerChoice],
            name: "Gravedigger card choice",
            accept: true,
            data: ["cardId": cardId, "cardType": cardType, "cardNumber": cardNumber]
        )
    }

    /// 掘墓人：選擇操作（加入手牌 / 立即使用）
    func submitGravediggerAction(action: String) async -> HandlerResult<Void> {
        Logger.gameImportant("⚰️ [InteractionHandler] Submitting action: \(action)")
        return await submitInteractionReaction(
            expectedTypes: [.gravediggerAction],
            name: "Gravedigger action",
            accept: true,
            data: ["action": action]
        )
    }
    
    // MARK: - Troublemaker Interactions
    
    /// 搗蛋鬼揭示選擇
    func submitTroublemakerRevealChoice(targetId: String, shouldReveal: Bool) async -> HandlerResult<Void> {
        Logger.gameImportant("😈 [InteractionHandler] Submitting reveal choice: \(shouldReveal ? "公開" : "保密")")
        return await submitInteractionReaction(
            expectedTypes: [.confirmReveal],
            name: "Troublemaker reveal",
            accept: shouldReveal,
            data: ["targetId": targetId, "shouldReveal": shouldReveal ? "true" : "false"]
        )
    }
    
    // MARK: - Shapeshifter Interactions
    
    /// 百變者：確認是否交換兩人流派牌
    func submitShapeshifterChoice(shouldSwap: Bool) async -> HandlerResult<Void> {
        Logger.gameImportant("🔄 [InteractionHandler] Submitting choice: swap=\(shouldSwap)")
        return await submitInteractionReaction(
            expectedTypes: [.shapeshifterConfirm],
            name: "Shapeshifter choice",
            accept: shouldSwap,
            data: ["shouldSwap": shouldSwap ? "true" : "false"]
        )
    }
    
    // MARK: - Reaction Submission Helper

    /// 統一 reaction 提交的 guard/isProcessing/do-catch/delegate 回呼
    /// - Parameters:
    ///   - expectedTypes: 允許的互動類型（任一匹配即可），nil 表示不檢查
    ///   - name: 日誌用名稱
    ///   - accept: 是否接受
    ///   - data: 附帶數據
    private func submitInteractionReaction(
        expectedTypes: [InteractionType]?,
        name: String,
        accept: Bool,
        data: [String: String]
    ) async -> HandlerResult<Void> {
        if context?.canCurrentPlayerSubmit == false {
            Logger.warning("⚠️ [InteractionHandler] Blocked in observer mode: \(name)")
            return .failure(GameError.invalidAction)
        }

        if let expectedTypes = expectedTypes {
            guard let pending = context?.pendingInteraction,
                  expectedTypes.contains(pending.type) else {
                Logger.error("❌ [InteractionHandler] No \(expectedTypes) interaction pending")
                return .failure(GameError.invalidAction)
            }
        }

        guard let syncService = syncService else {
            return .failure(GameError.syncError)
        }

        isProcessing = true
        defer { isProcessing = false }

        do {
            let reactionData = SubmissionData.ReactionData(
                interactionId: UUID().uuidString,
                accept: accept,
                data: data
            )
            let submission = GameSubmission(
                playerId: playerId,
                type: .reaction,
                data: .reaction(reactionData)
            )
            try await syncService.submitAction(submission)

            Logger.gameImportant("✅ [InteractionHandler] \(name) submitted")
            delegate?.interactionHandler(self, didCompleteWithError: nil)
            return .success(())
        } catch {
            Logger.error("❌ [InteractionHandler] Failed to submit \(name): \(error)")
            delegate?.interactionHandler(self, didCompleteWithError: error)
            return .failure(error)
        }
    }

    // MARK: - Incoming Interaction Routing

    /// PendingInteraction 到達時的主入口（從 VM applyState 路由而來）
    func handleIncomingInteraction(
        _ interaction: PendingInteraction,
        publicPlayers: [String: PublicPlayerData],
        advanceToNextCard: @escaping () async throws -> Void
    ) {
        Logger.gameImportant("🔔 Interaction request: \(interaction.type)")

        let result = interactionRequestHandler.preprocess(interaction, publicPlayers: publicPlayers)
        if let tokens = result.targetHonorTokens {
            delegate?.interactionHandler(self, didUpdateTargetHonorTokens: tokens)
        }

        if result.needsGravediggerExecute, let syncService = context?.syncService {
            Task {
                await interactionRequestHandler.handleGravediggerExecute(
                    interaction,
                    syncService: syncService,
                    subPhase: context?.subPhase,
                    round: context?.round ?? 0,
                    advanceToNextCard: advanceToNextCard
                )
            }
        }
    }

    // MARK: - General Interaction Methods

    /// 處理新的互動請求
    func handleInteraction(_ interaction: PendingInteraction) {
        currentInteraction = interaction
        delegate?.interactionHandler(self, didReceiveInteraction: interaction)
        Logger.info("🔔 [InteractionHandler] Received interaction: \(interaction.type)")
    }
    
    /// 清除當前互動
    func clearInteraction() {
        if let type = currentInteraction?.type {
            delegate?.interactionHandler(self, didClearInteraction: type)
        }
        currentInteraction = nil
    }
    
    // MARK: - State Queries
    
    /// 是否有待處理的互動
    var hasPendingInteraction: Bool {
        pendingInteraction != nil
    }
    
    /// 當前互動類型
    var currentInteractionType: InteractionType? {
        pendingInteraction?.type
    }
    
    /// 是否為反制牌互動
    var isCounterAttackInteraction: Bool {
        pendingInteraction?.type == .counterAttack
    }
    
    /// 是否為還施僧通知
    var isReflectorNotifyInteraction: Bool {
        pendingInteraction?.type == .reflectorNotify
    }
    
    /// 是否為靈魂商販互動
    var isSoulTraderInteraction: Bool {
        guard let type = pendingInteraction?.type else { return false }
        switch type {
        case .soulTraderChoice, .soulTraderViewFaction, .soulTraderViewTokens:
            return true
        default:
            return false
        }
    }
    
    /// 是否為掘墓人互動
    var isGravediggerInteraction: Bool {
        guard let type = pendingInteraction?.type else { return false }
        switch type {
        case .gravediggerChoice, .gravediggerAction:
            return true
        default:
            return false
        }
    }
}
