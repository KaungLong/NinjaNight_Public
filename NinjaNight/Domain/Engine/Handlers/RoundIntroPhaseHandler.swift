//
//  RoundIntroPhaseHandler.swift
//  NinjaNight
//
//  輪數顯示階段處理器
//  倒數後自動進入流派確認階段
//

import Foundation

// MARK: - RoundIntroPhaseHandler

/// 輪數顯示階段處理器
/// 不需要玩家確認，倒數後自動進入下一階段
nonisolated final class RoundIntroPhaseHandler: BasePhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var phaseType: GamePhase { .roundIntro }
    
    // MARK: - Override Methods
    
    override func onPhaseStart(context: PhaseContext) async throws {
        let countdown = context.roundIntroCountdown
        DomainLog.gameImportant("📍 Round \(context.round) intro started - \(countdown) seconds countdown")
        
        // Host 負責本輪的設置（發牌、分配陣營）
        if await context.syncService.isHost {
            try await setupRound(context: context)
        }
    }
    
    private func setupRound(context: PhaseContext) async throws {
        // 0. 記錄新輪次開始 (Log Separator)
        let logEntry = GameLogEntry.roundStarted(round: context.round)
        try await context.syncService.appendLog(logEntry)
        
        // 0.5 清空棄牌堆（每輪重置）
        try await context.syncService.clearDiscardPile()
        
        // 1. 重置玩家狀態 (復活) & 分配新陣營
        // 必須先復活，確保後續 publicData 初始化正確
        for player in context.allPlayers {
            try await context.syncService.updatePlayerAlive(player.id, isAlive: true)
        }
        DomainLog.game("🧟 Resurrected all players for round \(context.round)")
        
        // 準備本地玩家列表（用於初始化公開數據）
        var playersWithHand = context.allPlayers
        for i in 0..<playersWithHand.count {
            playersWithHand[i].isAlive = true
            playersWithHand[i].status = .waiting
        }
        
        try await assignFactionsAndDealCards(context: context, playersWithHand: &playersWithHand)

        // 額外公告：本回合恢復參與玩家
        let participationMap = await context.syncService.currentState?.roundParticipation ?? [:]
        let rejoinedPlayers = context.roundParticipants.filter {
            participationMap[$0.id]?.mode == .rejoinNextRound
        }
        for player in rejoinedPlayers {
            let entry = GameLogEntry(
                type: .playerConnectionChanged,
                actorId: "system",
                actorName: "系統",
                publicMessage: "\(player.displayName) 已於本回合恢復參與",
                isHighlight: true,
                round: context.round
            )
            try await context.syncService.appendLog(entry)
        }

        // 額外公告：本回合隔離/觀戰玩家
        let participantSet = Set(context.roundParticipantIds)
        let sidelined = context.allPlayers.filter { !participantSet.contains($0.id) }
        for player in sidelined {
            let entry = GameLogEntry(
                type: .playerConnectionChanged,
                actorId: "system",
                actorName: "系統",
                publicMessage: "\(player.displayName) 本回合為觀戰/隔離狀態，不參與發牌與行動",
                isHighlight: true,
                round: context.round
            )
            try await context.syncService.appendLog(entry)
        }
        
        // 3. 重置/初始化公開玩家數據（血量、手牌數、存活狀態）
        try await context.syncService.initializePublicPlayersData(playersWithHand)
        DomainLog.game("👥 Public player data reset for round \(context.round)")
        
        DomainLog.gameImportant("✅ Round \(context.round) setup complete")
    }
    
    /// 分配流派牌並發牌給所有玩家
    private func assignFactionsAndDealCards(
        context: PhaseContext, playersWithHand: inout [Player]
    ) async throws {
        let participants = context.roundParticipants
        let participantSet = Set(context.roundParticipantIds)
        let playerCount = participants.count

        // 非參與者：清空當回合手牌與流派
        for player in context.allPlayers where !participantSet.contains(player.id) {
            try await context.syncService.clearPlayerRoundData(player.id)
            if let index = playersWithHand.firstIndex(where: { $0.id == player.id }) {
                playersWithHand[index].hand = []
                playersWithHand[index].factionCard = nil
            }
        }

        guard !participants.isEmpty else {
            DomainLog.warning("⚠️ No participants available for round \(context.round), skipped dealing")
            return
        }

        let factions = GameSetupHelper.generateFactions(for: playerCount)
        for (index, player) in participants.enumerated() {
            if index < factions.count {
                let faction = PlayerFaction(type: factions[index].0, number: factions[index].1)
                try await context.syncService.updatePlayerFaction(player.id, faction: faction)
                if let pIndex = playersWithHand.firstIndex(where: { $0.id == player.id }) {
                    playersWithHand[pIndex].factionCard = FactionCard(faction: Faction(rawValue: faction.type) ?? .lotus, number: faction.number)
                }
                // 流派分配 Log 移至 FactionRevealPhaseHandler，避免在流派揭示前洩漏資訊
            }
        }
        DomainLog.game("🎭 Factions assigned for round \(context.round)")

        let allPlayerIds = participants.map { $0.id }
        let hostIdFromRoster = participants.first(where: { $0.isHost })?.id
        let hostIdFromSync = await context.syncService.playerId
        let hostId: String = {
            if let hostIdFromRoster, allPlayerIds.contains(hostIdFromRoster) {
                return hostIdFromRoster
            }
            if allPlayerIds.contains(hostIdFromSync) {
                return hostIdFromSync
            }
            return allPlayerIds.first ?? hostIdFromSync
        }()
        
        if hostId != hostIdFromSync {
            DomainLog.warning("⚠️ [Debug] Host ID mismatch: sync=\(hostIdFromSync), roster=\(hostIdFromRoster ?? "nil"), using=\(hostId)")
        }

        // 發牌 (每人 3 張) - 支援 Host 預先指定卡牌
        let requestedPresets = GameSetupHelper.resolvedHostPreAssignedPresets(limit: 3)
        if !requestedPresets.isEmpty {
            DomainLog.gameImportant("🎯 [Debug] Host preset request: \(requestedPresets.map(\.displayText)) | host=\(hostId)")
        }
        let hands = GameSetupHelper.generateHandsWithHostPreAssignment(
            hostId: hostId,
            allPlayerIds: allPlayerIds,
            cardsPerPlayer: 3
        )
        if !requestedPresets.isEmpty {
            let dealt = (hands[hostId] ?? []).map { "\($0.type.displayName)#\($0.number)" }
            DomainLog.gameImportant("🎯 [Debug] Host dealt hand (R\(context.round)): \(dealt)")
        }

        for player in participants {
            let hand = hands[player.id] ?? []
            try await context.syncService.updatePlayerHand(player.id, cards: hand)

            // 更新本地對象以便初始化公開數據
            if let pIndex = playersWithHand.firstIndex(where: { $0.id == player.id }) {
                playersWithHand[pIndex].hand = hand
            }
        }
        DomainLog.game("🎴 Hands dealt for round \(context.round)")
    }

    /// 不需要任何玩家確認
    override func getRequiredPlayers(allPlayers: [Player]) -> [String] {
        []  // 空陣列 = 不需要玩家確認
    }
    
    override func createNextPhaseProgress(context: PhaseContext) -> GameProgress {
        // 不需要玩家確認
        GameProgress(required: [], completed: [])
    }
    
    override func handleSubmission(playerId: String, submission: GameSubmission, context: PhaseContext) async throws -> Bool {
        // 不處理任何提交
        false
    }
    
    override func performPhaseEndLogic(context: PhaseContext) async throws -> SyncGameState? {
        DomainLog.gameImportant("📍 Round \(context.round) intro complete → entering factionReveal")
        
        // 進入流派確認階段
        var state = SyncGameState.factionReveal(round: context.round)
        state.roundParticipation = await context.syncService.currentState?.roundParticipation
        return state
    }
    
    override func autoSubmitForMockPlayer(playerId: String, context: PhaseContext) async throws {
        // 不需要 Mock 玩家行動
    }
}
