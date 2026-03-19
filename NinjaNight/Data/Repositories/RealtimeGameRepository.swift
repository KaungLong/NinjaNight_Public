//
//  RealtimeGameRepository.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - RealtimeGameRepository

/// Realtime Database 遊戲 Repository 實作
final class RealtimeGameRepository: GameRepository, @unchecked Sendable {
    
    // MARK: - Dependencies
    
    private let realtimeService: RealtimeDatabaseService
    
    // MARK: - Initialization
    
    init(realtimeService: RealtimeDatabaseService) {
        self.realtimeService = realtimeService
        Logger.info("RealtimeGameRepository initialized")
    }
    
    // MARK: - GameRepository
    
    func startGame(room: Room) async throws -> StartedGame {
        let state = GameState(
            phase: .dealing,
            round: 1,
            countdown: AppConfigStore.shared.readyCountdown,
            players: room.players
        )
        
        let gameId = room.id
        try await realtimeService.createGameState(gameId: gameId, state: state)
        Logger.game("Game started: \(gameId)")
        return StartedGame(gameId: gameId, initialState: state)
    }
    
    func endGame(gameId: String) async throws {
        try await realtimeService.deleteGame(gameId: gameId)
        Logger.game("Game ended: \(gameId)")
    }
    
    func getGameState(gameId: String) async throws -> GameState {
        guard let state = try await realtimeService.getGameState(gameId: gameId) else {
            throw GameError.gameNotFound
        }
        return state
    }
    
    func updatePhase(gameId: String, phase: GamePhase) async throws {
        try await realtimeService.updatePhase(gameId: gameId, phase: phase)
    }
    
    func updateSubPhase(gameId: String, subPhase: ActionSubPhase) async throws {
        try await realtimeService.updateSubPhase(gameId: gameId, subPhase: subPhase)
    }
    
    func updateCountdown(gameId: String, countdown: Int) async throws {
        try await realtimeService.updateCountdown(gameId: gameId, countdown: countdown)
    }
    
    func updatePlayer(gameId: String, player: Player) async throws {
        try await realtimeService.updatePlayer(gameId: gameId, player: player)
    }
    
    func setFactionCard(gameId: String, playerId: String, factionCard: FactionCard) async throws {
        try await realtimeService.setFactionCard(gameId: gameId, playerId: playerId, card: factionCard)
    }
    
    func setPlayerHand(gameId: String, playerId: String, hand: [NinjaCard]) async throws {
        try await realtimeService.setPlayerHand(gameId: gameId, playerId: playerId, hand: hand)
    }
    
    func killPlayer(gameId: String, playerId: String) async throws {
        try await realtimeService.killPlayer(gameId: gameId, playerId: playerId)
    }
    
    func submitAction(gameId: String, action: PlayerAction) async throws {
        try await realtimeService.submitAction(gameId: gameId, action: action)
    }
    
    func getActions(gameId: String, round: Int) async throws -> [PlayerAction] {
        try await realtimeService.getActions(gameId: gameId, round: round)
    }
    
    func observeGameState(gameId: String) -> AsyncStream<GameState> {
        realtimeService.observeGameState(gameId: gameId)
    }
    
    func observePlayers(gameId: String) -> AsyncStream<[Player]> {
        realtimeService.observePlayers(gameId: gameId)
    }
    
    func observeActions(gameId: String, subPhase: ActionSubPhase) -> AsyncStream<PlayerAction> {
        realtimeService.observeActions(gameId: gameId, subPhase: subPhase)
    }
}
