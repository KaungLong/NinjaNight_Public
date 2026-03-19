//
//  ActionExecutor.swift
//  NinjaNight
//
//  負責執行具體卡牌效果的邏輯單元
//  從 ActionSubPhaseHandler 中提取出來，實現邏輯與狀態管理的解耦
//

import Foundation

/// 負責執行卡牌效果
nonisolated final class ActionExecutor {
    
    // MARK: - Dependencies
    
    /// 這裡不需要長期持有狀態，僅提供方法
    // 依賴注入通常在方法層級完成 (傳入 PhaseContext)
    
    // MARK: - Public Methods
    
    /// 執行密探效果
    func executeSpy(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        context: PhaseContext
    ) async throws -> ActionResult {
        DomainLog.gameImportant("🔍 [Executor] Spy #\(card.number) by \(playerId) → target \(targetId)")
        
        let targetFaction = try await context.syncService.getPlayerFaction(targetId)
        
        DomainLog.gameImportant("🔍 [Executor] Spy result: \(targetId) is \(targetFaction.type)")
        
        let revealedInfo = ActionRevealedInfo(
            targetId: targetId,
            factionCard: FactionCard(
                faction: targetFaction.faction,
                number: targetFaction.number
            ),
            ninjaCard: nil
        )
        
        return ActionResult(
            success: true,
            description: "查看了 \(targetId) 的流派牌",
            revealedInfo: revealedInfo,
            killResult: nil,
            tricksterEffect: nil
        )
    }
    
    /// 執行隱士效果
    func executeHermit(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        context: PhaseContext
    ) async throws -> ActionResult {
        DomainLog.gameImportant("🧘 [Executor] Hermit #\(card.number) by \(playerId) → target \(targetId)")
        
        let targetFaction = try await context.syncService.getPlayerFaction(targetId)
        let targetHand = try await context.syncService.getPlayerHandForHost(targetId)
        
        let randomCard: NinjaCard? = targetHand.randomElement()
        
        DomainLog.gameImportant("🧘 [Executor] Hermit result: \(targetId) is \(targetFaction.type), card: \(randomCard?.displayText ?? "none")")
        
        let revealedInfo = ActionRevealedInfo(
            targetId: targetId,
            factionCard: FactionCard(
                faction: targetFaction.faction,
                number: targetFaction.number
            ),
            ninjaCard: randomCard
        )
        
        return ActionResult(
            success: true,
            description: "查看了 \(targetId) 的流派牌和一張忍者牌",
            revealedInfo: revealedInfo,
            killResult: nil,
            tricksterEffect: nil
        )
    }
    
    /// 執行盲眼刺客效果
    func executeAssassin(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        context: PhaseContext
    ) async throws -> ActionResult {
        DomainLog.gameImportant("🗡️ [Executor] Assassin #\(card.number) by \(playerId) → target \(targetId)")
        
        let targetHand = try await context.syncService.getPlayerHandForHost(targetId)
        let hasCounterCards = targetHand.contains { $0.type.isCounterCard }
        DomainLog.game("🛡️ [Executor] Target \(targetId) hand: \(targetHand.map { $0.type.rawValue }), hasCounterCards: \(hasCounterCards)")
        
        let interaction = PendingInteraction(
            type: .counterAttack,
            fromPlayerId: playerId,
            toPlayerId: targetId,
            status: .waiting,
            data: [
                "attackerCardType": NinjaCardType.blindAssassin.rawValue,
                "attackerCardNumber": String(card.number),
                "hasCounterCards": String(hasCounterCards)
            ]
        )
        
        DomainLog.gameImportant("⏳ [Executor] Waiting for target response, hasCounterCards: \(hasCounterCards)")
        
        return ActionResult(
            success: true,
            description: hasCounterCards ? "等待目標選擇是否使用反制牌..." : "等待目標確認死亡...",
            revealedInfo: nil,
            killResult: nil,
            tricksterEffect: nil,
            pendingInteraction: interaction
        )
    }
    
    /// 執行上忍效果
    func executeJonin(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        context: PhaseContext
    ) async throws -> ActionResult {
        DomainLog.gameImportant("👑 [Executor] Jonin #\(card.number) by \(playerId) → target \(targetId)")
        
        let targetFaction = try await context.syncService.getPlayerFaction(targetId)
        
        DomainLog.gameImportant("👑 [Executor] Jonin revealed: \(targetId) is \(targetFaction.type)")
        
        let revealedInfo = ActionRevealedInfo(
            targetId: targetId,
            factionCard: FactionCard(
                faction: targetFaction.faction,
                number: targetFaction.number
            ),
            ninjaCard: nil
        )
        
        return ActionResult(
            success: true,
            description: "上忍查看了 \(targetId) 的流派牌",
            revealedInfo: revealedInfo,
            killResult: nil,
            tricksterEffect: nil,
            isPlaceholder: false,
            awaitingKillDecision: true
        )
    }
    
    /// 執行騙徒效果
    func executeTrickster(
        card: NinjaCard,
        playerId: String,
        targetId: String,
        secondTargetId: String? = nil,
        context: PhaseContext
    ) async throws -> ActionResult {
        return try await TricksterExecutor.execute(
            card: card,
            playerId: playerId,
            targetId: targetId,
            secondTargetId: secondTargetId,
            context: context
        )
    }
}
