//
//  GamePhaseRuntime.swift
//  NinjaNight
//

import Foundation

// MARK: - GamePhaseRuntime

/// Domain-owned runtime port for phase handlers and engine helpers.
/// Outer layers may provide richer gateway types, but the engine only
/// depends on this narrowed contract.
@MainActor
protocol GamePhaseRuntime: AnyObject, Sendable {
    var playerId: String { get }
    var isHost: Bool { get }
    var currentState: SyncGameState? { get }

    func updateState(_ state: SyncGameState) async throws
    func updateProgress(_ progress: GameProgress) async throws
    func updatePlayerHand(_ playerId: String, cards: [NinjaCard]) async throws
    func updatePlayerFaction(_ playerId: String, faction: PlayerFaction) async throws
    func clearPlayerRoundData(_ playerId: String) async throws
    func updatePlayerAlive(_ playerId: String, isAlive: Bool) async throws
    func initializePublicPlayersData(_ players: [Player]) async throws
    func clearSubmission(_ playerId: String) async throws

    func giveHonorTokenToPlayer(_ playerId: String) async throws -> HonorToken?
    func transferHonorToken(from sourceId: String, to targetId: String) async throws -> HonorToken?
    func getPlayerHonorTokens(_ playerId: String) async throws -> [HonorToken]
    func exchangeSpecificTokens(
        myPlayerId: String,
        myTokenId: String,
        theirTokenId: String,
        theirPlayerId: String
    ) async throws
    func exchangeRandomToken(
        myPlayerId: String,
        myTokenId: String,
        theirPlayerId: String
    ) async throws -> HonorToken?

    func revealFactions(for playerIds: [String]) async throws
    func revealPlayerFaction(_ playerId: String) async throws -> String?
    func getPlayerFaction(_ playerId: String) async throws -> PlayerFaction
    func getPlayerFactionInfo(_ targetId: String) async throws -> (type: Faction, number: Int, displayText: String)

    func setPendingInteraction(_ interaction: PendingInteraction?) async throws
    func clearPendingInteraction() async throws

    func getPlayerHandForHost(_ playerId: String) async throws -> [NinjaCard]
    func removeCardFromPlayerHand(_ playerId: String, cardId: String) async throws
    func addCardToPlayerHand(_ playerId: String, card: NinjaCard) async throws
    func markAsShapeshifterTarget(_ playerId: String) async throws

    func addToDiscardPile(_ cards: [NinjaCard]) async throws
    func getDiscardPile() async throws -> [NinjaCard]
    func removeFromDiscardPile(cardId: UUID) async throws -> NinjaCard?
    func clearDiscardPile() async throws

    func appendLog(_ entry: GameLogEntry) async throws

    func submitActionForPlayer(_ playerId: String, submission: GameSubmission) async throws
}
