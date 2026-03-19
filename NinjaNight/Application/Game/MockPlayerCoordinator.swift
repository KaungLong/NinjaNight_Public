//
//  MockPlayerCoordinator.swift
//  NinjaNight
//
//  Mock 玩家自動提交協調器
//  負責統一管理 Mock 玩家的自動提交觸發邏輯
//

import Foundation

// MARK: - MockPlayerCoordinatorDelegate

/// MockPlayerCoordinator 需要 GameViewModel 處理的回調
@MainActor
protocol MockPlayerCoordinatorDelegate: AnyObject {
    func mockPlayerCoordinator(_ coordinator: MockPlayerCoordinator, handleCounterCardForPlayer playerId: String, interaction: PendingInteraction) async throws
    func mockPlayerCoordinator(_ coordinator: MockPlayerCoordinator, handleReflectorForAttacker attackerId: String) async throws
}

// MARK: - MockPlayerCoordinator

/// Mock 玩家自動提交協調器
/// 從 GameViewModel 提取，負責觸發 Mock 玩家的自動提交
@MainActor
final class MockPlayerCoordinator {

    // MARK: - Properties

    private weak var context: HandlerContext?
    private weak var delegate: MockPlayerCoordinatorDelegate?
    private var mockPlayerManager: MockPlayerManager?
    private var scheduledAutoSubmitKeys: Set<String> = []

    // MARK: - Initialization

    init() {}

    // MARK: - Setup

    func setContext(_ context: HandlerContext) {
        self.context = context
    }

    func setDelegate(_ delegate: MockPlayerCoordinatorDelegate) {
        self.delegate = delegate
    }

    func initializeMockPlayers(players: [Player]) {
        self.mockPlayerManager = MockPlayerManager(players: players)
    }

    /// Host 將指定玩家切換為暫時 mock 控制
    func enableTemporaryMockPlayer(_ playerId: String) {
        mockPlayerManager?.addForcedMockPlayer(playerId)
    }

    /// Host 將指定玩家取消暫時 mock 控制
    func disableTemporaryMockPlayer(_ playerId: String) {
        mockPlayerManager?.removeForcedMockPlayer(playerId)
    }

    func isAutomatedPlayer(_ playerId: String) -> Bool {
        mockPlayerManager?.isAutomatedPlayer(playerId) ?? false
    }

    // MARK: - Convenience Accessors

    private var pendingInteraction: PendingInteraction? { context?.pendingInteraction }
    private var phase: GamePhase { context?.phase ?? .waiting }
    private var step: ActionStep? { context?.step }
    private var currentExecution: CurrentExecution? { context?.currentExecution }
    private var syncService: (any GameSessionGateway)? { context?.syncService }
    private var progress: GameProgress { context?.progress ?? GameProgress() }
    private var allPlayers: [Player] { context?.players ?? [] }
    private var roundParticipantPlayers: [Player] { context?.roundParticipantPlayers ?? allPlayers }
    private var playerHonorTokens: [String: Int] { context?.playerHonorTokens ?? [:] }
    private var mockPlayerIds: [String] { mockPlayerManager?.mockPlayerIds ?? [] }

    // MARK: - Auto Submit (Progress Updated)

    /// 觸發 Mock 玩家自動提交（統一入口，進度更新時調用）
    func triggerAutoSubmit() async {
        let currentPhase = phase

        // execution 步驟必須走專用提交型別，不能退回 handler 的 cardSelection(skipped)
        if currentPhase == .action, step == .execution {
            _ = await handleActionExecutionAutoSubmit()
            return
        }

        // 特殊處理：Mock 玩家被攻擊時自動確認（反制牌）
        if let pending = pendingInteraction,
           pending.type == .counterAttack,
           mockPlayerIds.contains(pending.toPlayerId) {
            await handleMockCounterAttack(pending: pending)
            return
        }

        // 特殊處理：Mock 玩家是攻擊者被還施僧反擊時自動確認死亡
        if let pending = pendingInteraction,
           pending.type == .reflectorNotify,
           mockPlayerIds.contains(pending.toPlayerId) {
            await handleMockReflectorNotify(pending: pending)
            return
        }

        await mockPlayerManager?.onProgressUpdated(
            waitingPlayers: progress.waiting,
            targetPhase: currentPhase,
            handlerProvider: { [weak self] in
                guard let self = self,
                      let context = self.context else {
                    return (nil, nil, .waiting)
                }
                return (
                    handler: context.getCurrentPhaseHandler(),
                    context: context.makePhaseContext(),
                    currentPhase: self.phase
                )
            }
        )
    }

    // MARK: - Action Execution Auto Submit

    private func handleActionExecutionAutoSubmit() async -> Bool {
        if let pending = pendingInteraction {
            return await handlePendingInteractionAutoSubmit(pending)
        }

        if let execution = currentExecution {
            return await handleTargetSelectionAutoSubmit(execution: execution)
        }

        return await handleRevealConfirmationAutoSubmit()
    }

    private func handlePendingInteractionAutoSubmit(_ pending: PendingInteraction) async -> Bool {
        switch pending.type {
        case .counterAttack:
            guard isAutomatedPlayer(pending.toPlayerId), progress.waiting.contains(pending.toPlayerId) else {
                return false
            }
            await handleMockCounterAttack(pending: pending)
            return true

        case .reflectorNotify:
            guard isAutomatedPlayer(pending.toPlayerId), progress.waiting.contains(pending.toPlayerId) else {
                return false
            }
            await handleMockReflectorNotify(pending: pending)
            return true

        case .killDecision:
            let actorId = pending.fromPlayerId
            guard isAutomatedPlayer(actorId), progress.waiting.contains(actorId) else { return false }
            return scheduleSubmission(
                key: "pending:\(pending.id):killDecision:\(actorId)",
                minDelay: 0.6,
                maxDelay: 1.1
            ) { [weak self] in
                guard let self else { return }
                guard self.pendingInteraction?.id == pending.id,
                      self.progress.waiting.contains(actorId) else { return }
                let data = SubmissionData.killDecision(
                    SubmissionData.KillDecisionData(
                        shouldKill: false, // 需求：上忍一律放過
                        targetId: pending.toPlayerId
                    )
                )
                let submission = GameSubmission(
                    playerId: actorId,
                    type: .killDecision,
                    data: data
                )
                try await self.syncService?.submitActionForPlayer(actorId, submission: submission)
                Logger.gameImportant("🤖 Mock \(actorId) auto-submitted killDecision: spared")
            }

        case .confirmReveal:
            return await submitReactionForPending(
                pending,
                actorId: pending.fromPlayerId,
                accept: false,
                data: [
                    "targetId": pending.data?["targetId"] ?? "",
                    "shouldReveal": "false"
                ],
                reason: "confirmReveal"
            )

        case .soulTraderChoice:
            return await submitReactionForPending(
                pending,
                actorId: pending.fromPlayerId,
                accept: true,
                data: [
                    "targetId": pending.data?["targetId"] ?? "",
                    "choice": "faction"
                ],
                reason: "soulTraderChoice"
            )

        case .soulTraderViewFaction, .soulTraderViewTokens:
            return await submitSoulTraderViewReaction(pending)

        case .soulTraderSelectMyToken:
            return await submitSoulTraderSelectMyTokenReaction(pending)

        case .gravediggerChoice:
            return await submitGravediggerChoiceReaction(pending)

        case .gravediggerAction:
            return await submitReactionForPending(
                pending,
                actorId: pending.fromPlayerId,
                accept: true,
                data: ["action": "addToHand"],
                reason: "gravediggerAction"
            )

        case .shapeshifterConfirm:
            return await submitReactionForPending(
                pending,
                actorId: pending.fromPlayerId,
                accept: false,
                data: ["shouldSwap": "false"],
                reason: "shapeshifterConfirm"
            )

        case .gravediggerExecute:
            // Host 路由互動，不由 mock 玩家提交
            return false

        default:
            return false
        }
    }

    private func handleTargetSelectionAutoSubmit(execution: CurrentExecution) async -> Bool {
        let actorId = execution.playerId
        guard isAutomatedPlayer(actorId), progress.waiting.contains(actorId) else {
            return false
        }

        let targetIds = buildTargetIds(for: execution)
        guard !targetIds.isEmpty else {
            Logger.warning("⚠️ [Mock] Unable to build targetSelection for \(actorId)")
            return false
        }

        return scheduleSubmission(
            key: "execution:\(actorId):\(execution.cardType):\(execution.cardNumber)",
            minDelay: 0.6,
            maxDelay: 1.1
        ) { [weak self] in
            guard let self else { return }
            guard let current = self.currentExecution,
                  current.playerId == execution.playerId,
                  current.cardType == execution.cardType,
                  current.cardNumber == execution.cardNumber,
                  self.progress.waiting.contains(actorId) else {
                return
            }

            let submission = GameSubmission(
                playerId: actorId,
                type: .targetSelection,
                data: .target(SubmissionData.TargetData(targetIds: targetIds))
            )
            try await self.syncService?.submitActionForPlayer(actorId, submission: submission)
            Logger.gameImportant("🤖 Mock \(actorId) auto-submitted targetSelection: \(targetIds)")
        }
    }

    private func handleRevealConfirmationAutoSubmit() async -> Bool {
        guard let state = syncService?.currentState,
              state.revealedInfo != nil else {
            return false
        }

        guard let actorId = progress.waiting.first(where: { isAutomatedPlayer($0) }) else {
            return false
        }

        return scheduleSubmission(
            key: "confirmation:\(actorId):\(state.round):\(state.subPhase.map { String($0.rawValue) } ?? "none")",
            minDelay: 0.5,
            maxDelay: 0.9
        ) { [weak self] in
            guard let self else { return }
            guard self.pendingInteraction == nil,
                  self.currentExecution == nil,
                  self.progress.waiting.contains(actorId),
                  self.syncService?.currentState?.revealedInfo != nil else {
                return
            }

            let submission = GameSubmission(
                playerId: actorId,
                type: .confirmation,
                data: .confirm(confirmed: true)
            )
            try await self.syncService?.submitActionForPlayer(actorId, submission: submission)
            Logger.gameImportant("🤖 Mock \(actorId) auto-submitted confirmation")
        }
    }

    // MARK: - Submission Builders

    private func buildTargetIds(for execution: CurrentExecution) -> [String] {
        guard let cardType = NinjaCardType(rawValue: execution.cardType) else {
            return fallbackSingleTarget(for: execution.playerId)
        }

        let cardId = execution.cardId.flatMap(UUID.init(uuidString:)) ?? UUID()
        let card = NinjaCard(id: cardId, type: cardType, number: execution.cardNumber)
        let effect = card.cardEffect
        let gameContext = GameContext(
            players: roundParticipantPlayers,
            currentPlayerId: execution.playerId,
            honorTokens: playerHonorTokens
        )
        let validTargets = DefaultTargetValidator().validTargets(
            for: effect,
            from: execution.playerId,
            in: gameContext
        )

        guard let handler = context?.getHandlerForCard(card) else {
            return fallbackSingleTarget(for: execution.playerId)
        }

        switch handler.getTargetRequirement(for: card) {
        case .none:
            return []
        case .selfTarget:
            return [execution.playerId]
        case .single:
            if let first = validTargets.first?.id {
                return [first]
            }
            return fallbackSingleTarget(for: execution.playerId)
        case .dual:
            var ids = validTargets.map(\.id)
            if ids.count < 2 {
                let extras = roundParticipantPlayers
                    .filter { $0.isAlive }
                    .map(\.id)
                    .filter { !ids.contains($0) }
                ids.append(contentsOf: extras)
            }
            guard let first = ids.first else { return [] }
            let second = ids.dropFirst().first ?? first
            return [first, second]
        }
    }

    private func fallbackSingleTarget(for actorId: String) -> [String] {
        if let first = roundParticipantPlayers.first(where: { $0.isAlive && $0.id != actorId })?.id {
            return [first]
        }
        if let selfId = roundParticipantPlayers.first(where: { $0.id == actorId && $0.isAlive })?.id {
            return [selfId]
        }
        return []
    }

    private func submitReactionForPending(
        _ pending: PendingInteraction,
        actorId: String,
        accept: Bool,
        data: [String: String],
        reason: String
    ) async -> Bool {
        guard isAutomatedPlayer(actorId), progress.waiting.contains(actorId) else {
            return false
        }

        return scheduleSubmission(
            key: "pending:\(pending.id):\(reason):\(actorId)",
            minDelay: 0.6,
            maxDelay: 1.2
        ) { [weak self] in
            guard let self else { return }
            guard self.pendingInteraction?.id == pending.id,
                  self.progress.waiting.contains(actorId) else {
                return
            }

            let reaction = SubmissionData.ReactionData(
                interactionId: UUID().uuidString,
                accept: accept,
                data: data
            )
            let submission = GameSubmission(
                playerId: actorId,
                type: .reaction,
                data: .reaction(reaction)
            )
            try await self.syncService?.submitActionForPlayer(actorId, submission: submission)
            Logger.gameImportant("🤖 Mock \(actorId) auto-submitted reaction: \(reason)")
        }
    }

    private func submitGravediggerChoiceReaction(_ pending: PendingInteraction) async -> Bool {
        let actorId = pending.fromPlayerId
        guard isAutomatedPlayer(actorId), progress.waiting.contains(actorId) else {
            return false
        }

        guard let firstCard = parseGravediggerCards(pending.data?["cards"]).first,
              let cardId = firstCard["id"] else {
            Logger.warning("⚠️ [Mock] Gravedigger pending has no parsable cards")
            return false
        }

        let data: [String: String] = [
            "cardId": cardId,
            "cardType": firstCard["type"] ?? "",
            "cardNumber": firstCard["number"] ?? ""
        ]

        return await submitReactionForPending(
            pending,
            actorId: actorId,
            accept: true,
            data: data,
            reason: "gravediggerChoice"
        )
    }

    private func submitSoulTraderSelectMyTokenReaction(_ pending: PendingInteraction) async -> Bool {
        let actorId = pending.fromPlayerId
        guard isAutomatedPlayer(actorId), progress.waiting.contains(actorId) else {
            return false
        }

        guard let targetId = pending.data?["targetId"], !targetId.isEmpty else {
            Logger.warning("⚠️ [Mock] SoulTrader pending missing targetId")
            return false
        }

        do {
            guard let myToken = try await syncService?.getPlayerHonorTokens(actorId).randomElement() else {
                Logger.warning("⚠️ [Mock] SoulTrader no token for exchange, skip auto-submit")
                return false
            }

            var data: [String: String] = [
                "myTokenId": myToken.id.uuidString,
                "targetId": targetId
            ]
            let route = pending.data?["route"] ?? "A"
            data["route"] = route

            if route == "B",
               let theirTokenId = pending.data?["selectedTheirTokenId"] {
                data["theirTokenId"] = theirTokenId
            }

            return await submitReactionForPending(
                pending,
                actorId: actorId,
                accept: true,
                data: data,
                reason: "soulTraderSelectMyToken"
            )
        } catch {
            Logger.error("❌ [Mock] Failed to prepare SoulTrader token selection: \(error)")
            return false
        }
    }

    private func submitSoulTraderViewReaction(_ pending: PendingInteraction) async -> Bool {
        let actorId = pending.fromPlayerId
        guard isAutomatedPlayer(actorId), progress.waiting.contains(actorId) else {
            return false
        }
        guard let targetId = pending.data?["targetId"], !targetId.isEmpty else {
            Logger.warning("⚠️ [Mock] SoulTrader view pending missing targetId")
            return false
        }

        do {
            let myTokens = try await syncService?.getPlayerHonorTokens(actorId) ?? []
            let targetTokens = try await syncService?.getPlayerHonorTokens(targetId) ?? []
            let shouldExchange = !myTokens.isEmpty && !targetTokens.isEmpty

            // 規則：任一方無標記 -> 不交換
            guard shouldExchange else {
                return await submitReactionForPending(
                    pending,
                    actorId: actorId,
                    accept: false,
                    data: [
                        "action": "confirm_only",
                        "targetId": targetId
                    ],
                    reason: "soulTraderViewConfirm"
                )
            }

            // 規則：雙方都有標記 -> 必交換，且雙方都隨機挑一個可選標記
            switch pending.type {
            case .soulTraderViewFaction:
                guard let myToken = myTokens.randomElement() else { return false }
                return await submitReactionForPending(
                    pending,
                    actorId: actorId,
                    accept: true,
                    data: [
                        "targetId": targetId,
                        "myTokenId": myToken.id.uuidString,
                        "route": "A"
                    ],
                    reason: "soulTraderViewFactionExchange"
                )

            case .soulTraderViewTokens:
                guard let theirToken = targetTokens.randomElement() else { return false }
                return await submitReactionForPending(
                    pending,
                    actorId: actorId,
                    accept: true,
                    data: [
                        "targetId": targetId,
                        "theirTokenId": theirToken.id.uuidString,
                        "theirTokenValue": String(theirToken.value.rawValue),
                        "route": "B"
                    ],
                    reason: "soulTraderViewTokensExchange"
                )

            default:
                return false
            }
        } catch {
            Logger.error("❌ [Mock] Failed to prepare SoulTrader view reaction: \(error)")
            return false
        }
    }

    private func parseGravediggerCards(_ encoded: String?) -> [[String: String]] {
        guard let encoded, !encoded.isEmpty else { return [] }
        return encoded
            .components(separatedBy: ";;")
            .map { chunk in
                var card: [String: String] = [:]
                for pair in chunk.split(separator: "|") {
                    let parts = pair.split(separator: ":", maxSplits: 1)
                    guard parts.count == 2 else { continue }
                    card[String(parts[0])] = String(parts[1])
                }
                return card
            }
            .filter { !$0.isEmpty }
    }

    @discardableResult
    private func scheduleSubmission(
        key: String,
        minDelay: Double,
        maxDelay: Double,
        operation: @escaping @MainActor () async throws -> Void
    ) -> Bool {
        guard !scheduledAutoSubmitKeys.contains(key) else { return true }
        scheduledAutoSubmitKeys.insert(key)

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.scheduledAutoSubmitKeys.remove(key) }

            let delay = Double.random(in: minDelay...maxDelay)
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))

            do {
                try await operation()
            } catch {
                Logger.error("❌ Mock auto-submit failed (\(key)): \(error)")
            }
        }
        return true
    }

    // MARK: - Auto Submit (Phase Start)

    /// 針對特定階段觸發 Mock 玩家自動提交（用於 onPhaseStart 後直接調用）
    func triggerAutoSubmitForPhase(
        handler: any GamePhaseProtocol,
        context phaseContext: PhaseContext
    ) async {
        let requiredPlayers = handler.getRequiredPlayers(allPlayers: phaseContext.roundParticipants)

        Logger.gameImportant("🤖 [Debug] requiredPlayers: \(requiredPlayers.count), mockIds: \(mockPlayerIds.count)")

        let waitingMocks = requiredPlayers.filter { mockPlayerIds.contains($0) }

        guard !waitingMocks.isEmpty else {
            Logger.game("🤖 No mock players need to submit for \(handler.phaseType)")
            return
        }

        Logger.gameImportant("🤖 Triggering \(waitingMocks.count) mock players for \(handler.phaseType)")

        for mockId in waitingMocks {
            Task {
                do {
                    let delay = Double.random(in: 0.8...1.5)
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))

                    guard self.phase == handler.phaseType else {
                        Logger.game("🤖 Mock \(mockId) phase changed, skip")
                        return
                    }

                    try await handler.autoSubmitForMockPlayer(playerId: mockId, context: phaseContext)
                    Logger.gameImportant("🤖 Mock \(mockId) auto-submitted for \(handler.phaseType) ✅")
                } catch {
                    Logger.error("❌ Mock \(mockId) auto-submit failed: \(error)")
                }
            }
        }
    }

    // MARK: - Private Helpers

    private func handleMockCounterAttack(pending: PendingInteraction) async {
        let mockId = pending.toPlayerId
        let capturedPending = pending
        Task { @MainActor in
            do {
                try? await Task.sleep(nanoseconds: UInt64.random(in: 500_000_000...1_000_000_000))

                guard self.pendingInteraction?.type == .counterAttack,
                      self.pendingInteraction?.toPlayerId == mockId else {
                    Logger.gameImportant("🤖 Mock \(mockId) attack already handled, skip")
                    return
                }

                try await self.delegate?.mockPlayerCoordinator(self, handleCounterCardForPlayer: mockId, interaction: capturedPending)
                Logger.gameImportant("🤖 Mock \(mockId) auto-accepted attack (direct call)")
            } catch {
                Logger.error("❌ Mock \(mockId) auto-confirm failed: \(error)")
            }
        }
    }

    private func handleMockReflectorNotify(pending: PendingInteraction) async {
        let mockId = pending.toPlayerId
        Task { @MainActor in
            do {
                try? await Task.sleep(nanoseconds: UInt64.random(in: 800_000_000...1_500_000_000))

                guard self.pendingInteraction?.type == .reflectorNotify,
                      self.pendingInteraction?.toPlayerId == mockId else {
                    Logger.gameImportant("🤖 Mock \(mockId) reflector already handled, skip")
                    return
                }

                try await self.delegate?.mockPlayerCoordinator(self, handleReflectorForAttacker: mockId)
                Logger.gameImportant("🤖 Mock \(mockId) auto-confirmed reflector death")
            } catch {
                Logger.error("❌ Mock \(mockId) reflector confirm failed: \(error)")
            }
        }
    }
}
