//
//  MockGameSyncService.swift
//  NinjaNightTests
//
//  GameSessionGateway 的測試用假實作
//  只記錄呼叫與預設回傳值，不做任何 Firebase 操作
//

import Foundation
@testable import NinjaNight

@MainActor
final class MockGameSyncService: GameSessionGateway {

    // MARK: - Protocol Properties

    var gameId: String = "game_test"
    var playerId: String = "player_test"
    var isHost: Bool = true
    var hostControlStream: AsyncStream<HostControlState> = AsyncStream { _ in }
    var currentHostControl: HostControlState? = nil
    var stateStream: AsyncStream<SyncGameState> = AsyncStream { _ in }
    var currentState: SyncGameState? = nil
    var progressStream: AsyncStream<GameProgress> = AsyncStream { _ in }
    var handStream: AsyncStream<[NinjaCard]> = AsyncStream { _ in }
    var publicPlayersStream: AsyncStream<[String: PublicPlayerData]> = AsyncStream { _ in }
    var outboxCountStream: AsyncStream<Int> = AsyncStream { _ in }
    var presenceStream: AsyncStream<[String: PlayerPresence]> = AsyncStream { _ in }
    var logsStream: AsyncStream<GameLogEntry> = AsyncStream { _ in }
    var executionQueueStream: AsyncStream<[ExecutionQueueEntry]> = AsyncStream { _ in }

    // MARK: - Configurable Stubs

    var stubbedPlayerFactions: [String: PlayerFaction] = [:]
    var stubbedPlayerFactionInfo: [String: (type: Faction, number: Int, displayText: String)] = [:]
    var stubbedRevealedFactionText: [String: String] = [:]
    var stubbedPlayerTokens: [String: [HonorToken]] = [:]
    var stubbedTransferredToken: HonorToken? = nil
    var stubbedDiscardPile: [NinjaCard] = []
    var stubbedPlayerHands: [String: [NinjaCard]] = [:]

    // MARK: - Call Trackers

    var updatePlayerAliveCallArgs: [(id: String, isAlive: Bool)] = []
    var appendedLogs: [GameLogEntry] = []
    var setPendingInteractionCallArgs: [PendingInteraction?] = []
    var markAsShapeshifterTargetCallArgs: [String] = []
    var transferHonorTokenCallArgs: [(from: String, to: String)] = []
    var updatedStates: [SyncGameState] = []
    var updatedProgresses: [GameProgress] = []
    var clearedSubmissions: [String] = []
    var killedPlayerIds: [String] = []
    var submittedActions: [GameSubmission] = []
    var updatedExecutionQueues: [[ExecutionQueueEntry]?] = []
    var updatedPlayerFactions: [(playerId: String, faction: PlayerFaction)] = []
    var updatedPlayerHands: [(playerId: String, cards: [NinjaCard])] = []

    // MARK: - GameSessionGateway

    func start() async throws {}
    func stop() {}
    func resyncSnapshot() async throws {}
    func flushQueuedSubmissions() async throws {}
    func updateHostMode(_ isHost: Bool) {}
    func ensureHostControlInitialized(initialHostId: String) async throws {}
    func attemptHostFailover(expectedHostId: String, candidateHostId: String) async throws -> HostControlState? { nil }

    func updateState(_ state: SyncGameState) async throws {
        updatedStates.append(state)
    }
    func updateProgress(_ progress: GameProgress) async throws {
        updatedProgresses.append(progress)
    }
    func updatePlayerHand(_ playerId: String, cards: [NinjaCard]) async throws {
        updatedPlayerHands.append((playerId: playerId, cards: cards))
        stubbedPlayerHands[playerId] = cards
    }
    func updatePlayerFaction(_ playerId: String, faction: PlayerFaction) async throws {
        updatedPlayerFactions.append((playerId: playerId, faction: faction))
        stubbedPlayerFactions[playerId] = faction
    }
    func clearPlayerRoundData(_ playerId: String) async throws {}
    func updatePublicPlayerData(_ data: PublicPlayerData) async throws {}
    func initializePublicPlayersData(_ players: [Player]) async throws {}
    func observeSubmissions() -> AsyncStream<(String, GameSubmission)> { AsyncStream { _ in } }
    func clearSubmission(_ playerId: String) async throws {
        clearedSubmissions.append(playerId)
    }

    func updatePlayerAlive(_ playerId: String, isAlive: Bool) async throws {
        updatePlayerAliveCallArgs.append((id: playerId, isAlive: isAlive))
    }

    func getPlayerFaction(_ playerId: String) async throws -> PlayerFaction {
        guard let faction = stubbedPlayerFactions[playerId] else {
            throw GameSyncError.dataNotFound
        }
        return faction
    }

    func getPlayerFactionInfo(_ targetId: String) async throws -> (type: Faction, number: Int, displayText: String) {
        guard let info = stubbedPlayerFactionInfo[targetId] else {
            return (type: .lotus, number: 1, displayText: "蓮花1號")
        }
        return info
    }

    func revealPlayerFaction(_ playerId: String) async throws -> String? {
        return stubbedRevealedFactionText[playerId] ?? "蓮花1號"
    }

    func getPlayerHonorTokens(_ playerId: String) async throws -> [HonorToken] {
        return stubbedPlayerTokens[playerId] ?? []
    }

    func transferHonorToken(from sourceId: String, to targetId: String) async throws -> HonorToken? {
        transferHonorTokenCallArgs.append((from: sourceId, to: targetId))
        return stubbedTransferredToken
    }

    func getDiscardPile() async throws -> [NinjaCard] {
        return stubbedDiscardPile
    }

    func setPendingInteraction(_ interaction: PendingInteraction?) async throws {
        setPendingInteractionCallArgs.append(interaction)
    }

    func clearPendingInteraction() async throws {
        setPendingInteractionCallArgs.append(nil)
    }

    func markAsShapeshifterTarget(_ playerId: String) async throws {
        markAsShapeshifterTargetCallArgs.append(playerId)
    }

    func appendLog(_ entry: GameLogEntry) async throws {
        appendedLogs.append(entry)
    }

    func appendLogs(_ entries: [GameLogEntry]) async throws {
        appendedLogs.append(contentsOf: entries)
    }

    // MARK: - Stubs (unused in Trickster tests)

    func initializeHonorTokenPool() async throws {}
    func giveHonorTokenToPlayer(_ playerId: String) async throws -> HonorToken? { nil }
    func getPlayerTokenCount(_ playerId: String) async throws -> Int { 0 }
    func getAllPlayerScores() async throws -> [String: Int] { [:] }
    func revealAllFactions() async throws {}
    func revealFactions(for playerIds: [String]) async throws {}
    func getMyTokens() async throws -> [HonorToken] { [] }
    func getMyTotalScore() async throws -> Int { 0 }
    func getAllPlayerTokenCounts() async throws -> [String: Int] { [:] }
    func exchangeSpecificTokens(myPlayerId: String, myTokenId: String, theirTokenId: String, theirPlayerId: String) async throws {}
    func exchangeRandomToken(myPlayerId: String, myTokenId: String, theirPlayerId: String) async throws -> HonorToken? { nil }
    func updateExecutionQueue(_ queue: [ExecutionQueueEntry]?) async throws {
        updatedExecutionQueues.append(queue)
    }
    func getPlayerHandForHost(_ playerId: String) async throws -> [NinjaCard] {
        return stubbedPlayerHands[playerId] ?? []
    }
    func removeCardFromPlayerHand(_ playerId: String, cardId: String) async throws {}
    func addCardToPlayerHand(_ playerId: String, card: NinjaCard) async throws {}
    func killPlayer(_ playerId: String) async throws {
        killedPlayerIds.append(playerId)
    }
    func addToDiscardPile(_ cards: [NinjaCard]) async throws {}
    func removeFromDiscardPile(cardId: UUID) async throws -> NinjaCard? { nil }
    func clearDiscardPile() async throws {}
    func getAllDraftSelections() async throws -> [String: SubmissionData.DraftData] { [:] }
    func saveKeptCard(_ playerId: String, card: NinjaCard, round: Int) async throws {}
    func getKeptCard(_ playerId: String, round: Int) async throws -> NinjaCard? { nil }
    func clearKeptCards(_ playerId: String) async throws {}
    func submitActionForPlayer(_ playerId: String, submission: GameSubmission) async throws {}
    func submitAction(_ submission: GameSubmission) async throws {
        submittedActions.append(submission)
    }
    func getMyHand() async throws -> [NinjaCard] { [] }
    func getMyFaction() async throws -> PlayerFaction {
        PlayerFaction(type: "lotus", number: 1)
    }
}
