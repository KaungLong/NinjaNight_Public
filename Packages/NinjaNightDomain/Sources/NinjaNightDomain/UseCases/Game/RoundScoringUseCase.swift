//
//  RoundScoringUseCase.swift
//  NinjaNight
//
//  Domain UseCase：封裝單局結算邏輯
//  職責：勝負判定、首腦檢查、榮譽標記發放、最終勝利檢查
//

import Foundation

// MARK: - ScoringResult

/// 結算計算結果
struct ScoringResult {
    let result: RoundResult
    let drawnTokens: [String: HonorToken]
    let finalWinners: [String]
}

// MARK: - Protocol

protocol RoundScoringUseCaseProtocol: AnyObject {
    /// 計算本局結算結果（在上忍階段結束後、進入 Reveal 前執行）
    /// 包含：勝負判定、首腦檢查、榮譽標記發放、最終勝利檢查
    func calculateRoundScoring(players: [Player]) async throws -> ScoringResult
}

// MARK: - Implementation

final class RoundScoringUseCase: RoundScoringUseCaseProtocol {

    private let syncService: any GameSyncServiceProtocol

    init(syncService: any GameSyncServiceProtocol) {
        self.syncService = syncService
    }

    // MARK: - Public Methods

    /// 計算本局結算結果（在上忍階段結束後、進入 Reveal 前執行）
    /// 包含：勝負判定、首腦檢查、榮譽標記發放、最終勝利檢查
    func calculateRoundScoring(players: [Player]) async throws -> ScoringResult {
        // 1. 從 Firebase 獲取最新的流派和手牌資料
        let playersWithData = await fetchPlayerDataForScoring(
            players: players, syncService: syncService
        )

        // 2. 計算勝負（含首腦檢查）
        let result = calculateRoundResultWith(players: playersWithData)
        DomainLog.gameImportant("🏆 [Scoring] Winner: \(result.winnerDisplayText)")
        DomainLog.gameImportant("🎖️ [Scoring] Token Recipients: \(result.tokenRecipients)")

        // 3. 發放榮譽標記
        var drawnTokens: [String: HonorToken] = [:]
        for playerId in result.tokenRecipients {
            do {
                if let token = try await syncService.giveHonorTokenToPlayer(playerId) {
                    drawnTokens[playerId] = token
                    DomainLog.game("🎁 [Scoring] Player \(playerId) received token worth \(token.value.rawValue) points")
                }
            } catch {
                DomainLog.error("❌ [Scoring] Failed to give token to \(playerId): \(error)")
            }
        }

        // 4. 檢查最終勝利（10分或以上，同分比標記數）
        let scores = try await syncService.getAllPlayerScores()
        let tokenCounts = try await syncService.getAllPlayerTokenCounts()
        let playerFinalScores = scores.map { playerId, totalScore in
            PlayerFinalScore(
                playerId: playerId,
                totalScore: totalScore,
                tokenCount: tokenCounts[playerId] ?? 0
            )
        }
        let finalWinners = FinalVictoryPolicy.determineWinners(playerFinalScores)
        if !finalWinners.isEmpty {
            DomainLog.gameImportant("🎉 [Scoring] Final winners: \(finalWinners)")
        }

        return ScoringResult(result: result, drawnTokens: drawnTokens, finalWinners: finalWinners)
    }

    // MARK: - Data Fetching

    /// 從 Firebase 獲取每位玩家的流派和手牌資料
    private func fetchPlayerDataForScoring(
        players: [Player], syncService: any GameSyncServiceProtocol
    ) async -> [Player] {
        var playersWithData = players
        for i in 0..<playersWithData.count {
            let playerId = playersWithData[i].id

            // 獲取流派資料
            do {
                let faction = try await syncService.getPlayerFaction(playerId)
                let factionCard = FactionCard(faction: faction.faction, number: faction.number)
                playersWithData[i].factionCard = factionCard
            } catch {
                DomainLog.error("❌ [Scoring] Failed to fetch faction for \(playerId): \(error)")
            }

            // 獲取手牌資料（用於首腦檢查）
            do {
                let hand = try await syncService.getPlayerHandForHost(playerId)
                playersWithData[i].hand = hand
                DomainLog.game("🃏 [Scoring] Player \(playerId) has \(hand.count) cards")
            } catch {
                DomainLog.error("❌ [Scoring] Failed to fetch hand for \(playerId): \(error)")
            }
        }
        return playersWithData
    }

    // MARK: - Private Helper Methods

    /// 計算單局勝負（含首腦檢查）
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
        for player in players where player.isAlive {
            if player.hand.contains(where: { $0.type == .mastermind }) {
                let isRonin = player.factionCard?.faction == .ronin

                if isRonin {
                    DomainLog.gameImportant("👑 [Scoring] Ronin holds Mastermind!")
                    return RoundResult(
                        winner: .roninMastermind,
                        mastermindHolder: player.id,
                        lotusAlivePlayers: [],
                        craneAlivePlayers: [],
                        roninAlivePlayers: [player.id],
                        tokenRecipients: [player.id]
                    )
                } else {
                    let winner: RoundWinner = player.factionCard!.faction == .lotus ? .lotus : .crane
                    let roninAlive = alivePlayers(faction: .ronin, players: players)
                    let factionPlayerIds = allPlayersOfFaction(player.factionCard!.faction, players: players)

                    DomainLog.gameImportant("👑 [Scoring] \(winner) faction holds Mastermind!")

                    return RoundResult(
                        winner: winner,
                        mastermindHolder: player.id,
                        lotusAlivePlayers: winner == .lotus ? alivePlayers(faction: .lotus, players: players) : [],
                        craneAlivePlayers: winner == .crane ? alivePlayers(faction: .crane, players: players) : [],
                        roninAlivePlayers: roninAlive,
                        tokenRecipients: factionPlayerIds + roninAlive
                    )
                }
            }
        }
        return nil
    }

    /// 計算一般勝負
    private func calculateNormalVictory(players: [Player]) -> RoundResult {
        let lotusAlive = alivePlayers(faction: .lotus, players: players)
        let craneAlive = alivePlayers(faction: .crane, players: players)
        let roninAlive = alivePlayers(faction: .ronin, players: players)

        DomainLog.gameImportant("📊 [Scoring] Alive - Lotus: \(lotusAlive.count), Crane: \(craneAlive.count), Ronin: \(roninAlive.count)")

        if lotusAlive.count > craneAlive.count {
            return buildRoundResult(winner: .lotus, players: players,
                                    lotusAlive: lotusAlive, craneAlive: craneAlive, roninAlive: roninAlive)
        } else if craneAlive.count > lotusAlive.count {
            return buildRoundResult(winner: .crane, players: players,
                                    lotusAlive: lotusAlive, craneAlive: craneAlive, roninAlive: roninAlive)
        } else {
            // 人數相同：檢查是否平手
            if isTie(lotusAlive: lotusAlive, craneAlive: craneAlive, players: players) {
                return buildRoundResult(winner: .tie, players: players,
                                        lotusAlive: lotusAlive, craneAlive: craneAlive, roninAlive: roninAlive)
            } else {
                // 比較編號總和
                let lotusSum = lotusAlive.compactMap { id in
                    players.first(where: { $0.id == id })?.factionCard?.number
                }.reduce(0, +)
                let craneSum = craneAlive.compactMap { id in
                    players.first(where: { $0.id == id })?.factionCard?.number
                }.reduce(0, +)

                let winner: RoundWinner = lotusSum < craneSum ? .lotus : .crane
                return buildRoundResult(winner: winner, players: players,
                                        lotusAlive: lotusAlive, craneAlive: craneAlive, roninAlive: roninAlive)
            }
        }
    }

    /// 構建 RoundResult（統一陣營勝負的 tokenRecipients 計算）
    private func buildRoundResult(
        winner: RoundWinner, players: [Player],
        lotusAlive: [String], craneAlive: [String], roninAlive: [String]
    ) -> RoundResult {
        let tokenRecipients: [String]
        switch winner {
        case .lotus:
            tokenRecipients = allPlayersOfFaction(.lotus, players: players) + roninAlive
        case .crane:
            tokenRecipients = allPlayersOfFaction(.crane, players: players) + roninAlive
        case .tie:
            tokenRecipients = lotusAlive + craneAlive + roninAlive
        default:
            tokenRecipients = roninAlive
        }
        return RoundResult(
            winner: winner,
            mastermindHolder: nil,
            lotusAlivePlayers: lotusAlive,
            craneAlivePlayers: craneAlive,
            roninAlivePlayers: roninAlive,
            tokenRecipients: tokenRecipients
        )
    }

    private func alivePlayers(faction: Faction, players: [Player]) -> [String] {
        players.filter { $0.isAlive && $0.factionCard?.faction == faction }.map { $0.id }
    }

    private func allPlayersOfFaction(_ faction: Faction, players: [Player]) -> [String] {
        players.filter { $0.factionCard?.faction == faction }.map { $0.id }
    }

    private func isTie(lotusAlive: [String], craneAlive: [String], players: [Player]) -> Bool {
        let lotusNumbers = lotusAlive.compactMap { id in
            players.first(where: { $0.id == id })?.factionCard?.number
        }.sorted()
        let craneNumbers = craneAlive.compactMap { id in
            players.first(where: { $0.id == id })?.factionCard?.number
        }.sorted()
        return lotusNumbers == craneNumbers
    }
}
