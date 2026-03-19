//
//  ScoringPhaseHandler.swift
//  NinjaNight
//
//  結算階段處理器
//  計算單局勝負、發放榮譽標記、檢查最終勝利
//

import Foundation

// MARK: - ScoringPhaseHandler

/// 結算階段處理器
///
/// **職責**：
/// 1. 計算單局勝負（首腦檢查 → 一般勝負 → 平手）
/// 2. 發放榮譽標記給獲勝者
/// 3. 檢查最終勝利條件（≥10 分）
/// 4. 決定下一步：下一局 or 遊戲結束
nonisolated final class ScoringPhaseHandler: BasePhaseHandler, @unchecked Sendable {
    
    // MARK: - Override Properties
    
    override var phaseType: GamePhase { .scoring }
    
    // MARK: - Override Methods
    
    override func onPhaseStart(context: PhaseContext) async throws {
        DomainLog.gameImportant("📍 Scoring phase started - reading pre-calculated results")
        
        // 結算已在上忍階段結束時完成（GameViewModel.calculateRoundScoring）
        // 這裡只需讀取已計算的結果並更新進度
        
        // 從緩存的 state 讀取結果（已在 reveal phase 寫入）
        if let cachedState = await context.syncService.currentState,
           let roundResult = cachedState.roundResult {
            DomainLog.gameImportant("🏆 [Scoring] Using pre-calculated result: \(roundResult.winnerDisplayText)")
            DomainLog.gameImportant("🎖️ [Scoring] Token recipients: \(roundResult.tokenRecipients)")
            
            // 如果有最終勝利者也需要保留
            if let finalWinners = cachedState.finalWinners, !finalWinners.isEmpty {
                DomainLog.gameImportant("🎉 [Scoring] Final winners: \(finalWinners)")
            }
        } else {
            DomainLog.error("❌ [Scoring] No pre-calculated roundResult found, this should not happen!")
        }
        
        DomainLog.gameImportant("✅ Scoring phase ready, waiting for all players to confirm")
    }
    
    // MARK: - Honor Token Distribution
    
    /// 發放榮譽標記給所有獲勝者
    /// - Returns: 每位玩家抽到的標記
    private func distributeHonorTokens(recipients: [String], context: PhaseContext) async -> [String: HonorToken] {
        var drawnTokens: [String: HonorToken] = [:]
        
        for playerId in recipients {
            do {
                if let token = try await context.syncService.giveHonorTokenToPlayer(playerId) {
                    drawnTokens[playerId] = token
                    DomainLog.game("🎁 Player \(playerId) received honor token worth \(token.value.rawValue) points")
                }
            } catch {
                DomainLog.error("❌ Failed to give honor token to \(playerId): \(error)")
            }
        }
        
        return drawnTokens
    }
    
    override func createNextPhaseProgress(context: PhaseContext) -> GameProgress {
        // 結算階段需要所有玩家確認
        DomainLog.game("📋 Scoring phase requires all \(context.roundParticipants.count) participants to confirm")
        return .requiringAll(context.roundParticipants)
    }
    
    override func handleSubmission(playerId: String, submission: GameSubmission, context: PhaseContext) async throws -> Bool {
        return handleConfirmationSubmission(playerId: playerId, submission: submission, phaseName: "scoring")
    }
    
    override func performPhaseEndLogic(context: PhaseContext) async throws -> SyncGameState? {
        DomainLog.gameImportant("📍 Scoring phase complete")
        
        // 從 stateStream 讀取當前遊戲狀態
        // 直接從 syncService 讀取緩存的當前狀態，避免 await 導致無限等待
        guard let state = await context.syncService.currentState else {
            DomainLog.error("❌ Failed to read current state (cache miss)")
            return nil
        }
        
        // 讀取結算結果
        guard let result = state.roundResult else {
            DomainLog.error("❌ No round result found in scoring phase")
            return nil
        }
        
        // 檢查是否有最終勝利者
        // 修改：不直接與跳轉，而是設置彈窗標記，讓 UI 倒數
        // UI 倒數結束後會調用 proceedAfterVictoryCheck()
        
        var nextState = SyncGameState.scoring(round: context.round)
        // 保留原本的結算結果
        nextState.roundResult = result
        nextState.finalWinners = state.finalWinners
        nextState.drawnTokens = state.drawnTokens
        
        // 設置彈窗標記
        nextState.showVictoryCheck = true
        
        DomainLog.gameImportant("🏁 Scoring confirmed, showing victory check popup (has winners: \(state.finalWinners != nil))")
        
        return nextState
    }
    
    override func autoSubmitForMockPlayer(playerId: String, context: PhaseContext) async throws {
        // 🔧 Scoring phase 需要較長延遲，確保 onPhaseStart（標記發放）完成
        let delay = Double.random(in: 2.0...3.0)
        try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        
        let submission = GameSubmission(
            playerId: playerId,
            type: .confirmation,
            data: .confirm(confirmed: true)
        )
        try await context.syncService.submitActionForPlayer(playerId, submission: submission)
        DomainLog.game("🤖 Mock \(playerId) auto-confirmed scoring after \(String(format: "%.1f", delay))s")
    }
    
    // MARK: - Victory Calculation
    
    /// 計算單局勝負（使用 context.allPlayers）
    private func calculateRoundResult(context: PhaseContext) -> RoundResult {
        return calculateRoundResultWith(players: context.roundParticipants)
    }
    
    /// 計算單局勝負（使用傳入的玩家列表，支持預先更新流派資料）
    private func calculateRoundResultWith(players: [Player]) -> RoundResult {
        // 1. 檢查首腦
        if let mastermindResult = checkMastermind(players: players) {
            return mastermindResult
        }
        
        // 2. 一般勝負
        return calculateNormalVictory(players: players)
    }
    
    /// 檢查是否有玩家持有首腦
    private func checkMastermind(players: [Player]) -> RoundResult? {
        // 遍歷存活玩家檢查手牌
        for player in players where player.isAlive {
            if player.hand.contains(where: { $0.type == .mastermind }) {
                let isRonin = player.factionCard?.faction == .ronin
                
                if isRonin {
                    // 浪人持有首腦：只有浪人獲得榮譽標記
                    DomainLog.gameImportant("👑 Ronin holds Mastermind! Only ronin wins.")
                    return RoundResult(
                        winner: .roninMastermind,
                        mastermindHolder: player.id,
                        lotusAlivePlayers: [],
                        craneAlivePlayers: [],
                        roninAlivePlayers: [player.id],
                        tokenRecipients: [player.id]
                    )
                } else {
                    // 門派持有首腦：該門派全員 + 存活浪人
                    let winner: RoundWinner = player.factionCard!.faction == .lotus ? .lotus : .crane
                    let roninAlive = alivePlayers(faction: .ronin, players: players)
                    let factionPlayers = allPlayers(faction: player.factionCard!.faction, players: players)
                    
                    DomainLog.gameImportant("👑 \(winner) faction holds Mastermind! Faction + ronin win.")
                    
                    return RoundResult(
                        winner: winner,
                        mastermindHolder: player.id,
                        lotusAlivePlayers: winner == .lotus ? alivePlayers(faction: .lotus, players: players) : [],
                        craneAlivePlayers: winner == .crane ? alivePlayers(faction: .crane, players: players) : [],
                        roninAlivePlayers: roninAlive,
                        tokenRecipients: factionPlayers + roninAlive
                    )
                }
            }
        }
        return nil
    }
    
    /// 計算一般勝負
    private func calculateNormalVictory(players: [Player]) -> RoundResult {
        // 詳細 Debug 資訊（針對計分疑慮）
        let debugInfo = players.map { 
            "\($0.displayName): \($0.factionCard?.faction.displayName ?? "?") (\($0.isAlive ? "Alive" : "Dead"))"
        }.joined(separator: ", ")
        DomainLog.gameImportant("🔍 [Scoring Debug] Player Status: \(debugInfo)")
        
        let lotusAlive = alivePlayers(faction: .lotus, players: players)
        let craneAlive = alivePlayers(faction: .crane, players: players)
        let roninAlive = alivePlayers(faction: .ronin, players: players)
        
        DomainLog.gameImportant("📊 Alive count - Lotus: \(lotusAlive.count), Crane: \(craneAlive.count), Ronin: \(roninAlive.count)")
        
        // 比較人數
        if lotusAlive.count > craneAlive.count {
            DomainLog.gameImportant("🏆 [Scoring Debug] Victory: LOTUS (Lotus > Crane)")
            // 蓮花派獲勝
            return RoundResult(
                winner: .lotus,
                mastermindHolder: nil,
                lotusAlivePlayers: lotusAlive,
                craneAlivePlayers: craneAlive,
                roninAlivePlayers: roninAlive,
                tokenRecipients: allPlayers(faction: .lotus, players: players) + roninAlive
            )
        } else if craneAlive.count > lotusAlive.count {
            DomainLog.gameImportant("🏆 [Scoring Debug] Victory: CRANE (Crane > Lotus)")
            // 仙鶴派獲勝
            return RoundResult(
                winner: .crane,
                mastermindHolder: nil,
                lotusAlivePlayers: lotusAlive,
                craneAlivePlayers: craneAlive,
                roninAlivePlayers: roninAlive,
                tokenRecipients: allPlayers(faction: .crane, players: players) + roninAlive
            )
        } else {
            // 人數相同：檢查平手
            if isTie(lotusAlive: lotusAlive, craneAlive: craneAlive, players: players) {
                DomainLog.gameImportant("🏆 [Scoring Debug] Victory: TIE (Tie confirmed)")
                // 平手：雙方存活者 + 存活浪人
                DomainLog.gameImportant("⚖️ Tie! Both factions have same alive players.")
                return RoundResult(
                    winner: .tie,
                    mastermindHolder: nil,
                    lotusAlivePlayers: lotusAlive,
                    craneAlivePlayers: craneAlive,
                    roninAlivePlayers: roninAlive,
                    tokenRecipients: lotusAlive + craneAlive + roninAlive
                )
            } else {
                // 人數相同但編號不同：比較編號總和
                let lotusNumberSum = lotusAlive.compactMap { id in
                    players.first(where: { $0.id == id })?.factionCard?.number
                }.reduce(0, +)
                
                let craneNumberSum = craneAlive.compactMap { id in
                    players.first(where: { $0.id == id })?.factionCard?.number
                }.reduce(0, +)
                
                DomainLog.game("📊 Number sum - Lotus: \(lotusNumberSum), Crane: \(craneNumberSum)")
                
                if lotusNumberSum < craneNumberSum {
                    // 蓮花派獲勝（編號總和小）
                    DomainLog.gameImportant("🪷 Lotus wins by lower number sum!")
                    return RoundResult(
                        winner: .lotus,
                        mastermindHolder: nil,
                        lotusAlivePlayers: lotusAlive,
                        craneAlivePlayers: craneAlive,
                        roninAlivePlayers: roninAlive,
                        tokenRecipients: allPlayers(faction: .lotus, players: players) + roninAlive
                    )
                } else {
                    // 仙鶴派獲勝（編號總和小）
                    DomainLog.gameImportant("🦢 Crane wins by lower number sum!")
                    return RoundResult(
                        winner: .crane,
                        mastermindHolder: nil,
                        lotusAlivePlayers: lotusAlive,
                        craneAlivePlayers: craneAlive,
                        roninAlivePlayers: roninAlive,
                        tokenRecipients: allPlayers(faction: .crane, players: players) + roninAlive
                    )
                }
            }
        }
    }
    
    /// 檢查平手條件：流派編號完全對應
    private func isTie(lotusAlive: [String], craneAlive: [String], players: [Player]) -> Bool {
        let lotusNumbers = lotusAlive.compactMap { id in
            players.first(where: { $0.id == id })?.factionCard?.number
        }.sorted()
        
        let craneNumbers = craneAlive.compactMap { id in
            players.first(where: { $0.id == id })?.factionCard?.number
        }.sorted()
        
        return lotusNumbers == craneNumbers
    }
    
    // MARK: - Helper Methods
    
    /// 取得指定陣營的存活玩家 ID 列表
    private func alivePlayers(faction: Faction, players: [Player]) -> [String] {
        players.filter { player in
            player.isAlive && player.factionCard?.faction == faction
        }.map { $0.id }
    }
    
    /// 取得指定陣營的所有玩家 ID 列表（含死亡者）
    private func allPlayers(faction: Faction, players: [Player]) -> [String] {
        players.filter { player in
            player.factionCard?.faction == faction
        }.map { $0.id }
    }
}
