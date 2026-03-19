//
//  GameSessionGateway.swift
//  NinjaNight
//

import Foundation

protocol GameSessionGateway: GamePhaseRuntime, AnyObject, Sendable {
    var gameId: String { get }
    var playerId: String { get }
    var isHost: Bool { get }
    var hostControlStream: AsyncStream<HostControlState> { get }
    var currentHostControl: HostControlState? { get }

    var stateStream: AsyncStream<SyncGameState> { get }
    var currentState: SyncGameState? { get }
    var progressStream: AsyncStream<GameProgress> { get }
    var handStream: AsyncStream<[NinjaCard]> { get }
    var publicPlayersStream: AsyncStream<[String: PublicPlayerData]> { get }
    var outboxCountStream: AsyncStream<Int> { get }
    var presenceStream: AsyncStream<[String: PlayerPresence]> { get }
    var logsStream: AsyncStream<GameLogEntry> { get }
    var executionQueueStream: AsyncStream<[ExecutionQueueEntry]> { get }

    func updateState(_ state: SyncGameState) async throws
    func updateProgress(_ progress: GameProgress) async throws
    func updatePlayerHand(_ playerId: String, cards: [NinjaCard]) async throws
    func updatePlayerFaction(_ playerId: String, faction: PlayerFaction) async throws
    func clearPlayerRoundData(_ playerId: String) async throws
    func updatePlayerAlive(_ playerId: String, isAlive: Bool) async throws
    func updatePublicPlayerData(_ data: PublicPlayerData) async throws
    func initializePublicPlayersData(_ players: [Player]) async throws
    func observeSubmissions() -> AsyncStream<(String, GameSubmission)>
    func clearSubmission(_ playerId: String) async throws
    func getPlayerFaction(_ playerId: String) async throws -> PlayerFaction

    func initializeHonorTokenPool() async throws
    func giveHonorTokenToPlayer(_ playerId: String) async throws -> HonorToken?
    func getPlayerTokenCount(_ playerId: String) async throws -> Int
    func getAllPlayerScores() async throws -> [String: Int]
    func transferHonorToken(from sourceId: String, to targetId: String) async throws -> HonorToken?

    func revealAllFactions() async throws
    func revealFactions(for playerIds: [String]) async throws

    func getMyTokens() async throws -> [HonorToken]
    func getMyTotalScore() async throws -> Int
    func getAllPlayerTokenCounts() async throws -> [String: Int]
    func getPlayerHonorTokens(_ playerId: String) async throws -> [HonorToken]
    func exchangeSpecificTokens(myPlayerId: String, myTokenId: String, theirTokenId: String, theirPlayerId: String) async throws
    func exchangeRandomToken(myPlayerId: String, myTokenId: String, theirPlayerId: String) async throws -> HonorToken?

    func revealPlayerFaction(_ playerId: String) async throws -> String?

    func setPendingInteraction(_ interaction: PendingInteraction?) async throws
    func clearPendingInteraction() async throws
    func updateExecutionQueue(_ queue: [ExecutionQueueEntry]?) async throws

    func getPlayerHandForHost(_ playerId: String) async throws -> [NinjaCard]
    func removeCardFromPlayerHand(_ playerId: String, cardId: String) async throws
    func addCardToPlayerHand(_ playerId: String, card: NinjaCard) async throws
    func killPlayer(_ playerId: String) async throws
    func markAsShapeshifterTarget(_ playerId: String) async throws

    func addToDiscardPile(_ cards: [NinjaCard]) async throws
    func getDiscardPile() async throws -> [NinjaCard]
    func removeFromDiscardPile(cardId: UUID) async throws -> NinjaCard?
    func clearDiscardPile() async throws

    func getAllDraftSelections() async throws -> [String: SubmissionData.DraftData]
    func saveKeptCard(_ playerId: String, card: NinjaCard, round: Int) async throws
    func getKeptCard(_ playerId: String, round: Int) async throws -> NinjaCard?
    func clearKeptCards(_ playerId: String) async throws

    func appendLog(_ entry: GameLogEntry) async throws
    func appendLogs(_ entries: [GameLogEntry]) async throws

    func submitActionForPlayer(_ playerId: String, submission: GameSubmission) async throws
    func getPlayerFactionInfo(_ targetId: String) async throws -> (type: Faction, number: Int, displayText: String)

    func submitAction(_ submission: GameSubmission) async throws
    func getMyHand() async throws -> [NinjaCard]
    func getMyFaction() async throws -> PlayerFaction

    func start() async throws
    func resyncSnapshot() async throws
    func flushQueuedSubmissions() async throws
    func updateHostMode(_ isHost: Bool)
    func ensureHostControlInitialized(initialHostId: String) async throws
    func attemptHostFailover(expectedHostId: String, candidateHostId: String) async throws -> HostControlState?
    func stop()
}
