//
//  LoadGameContextUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - GameLoadContext

struct GameLoadContext: Sendable {
    let room: Room
    let currentUserId: String

    var isHost: Bool {
        room.hostId == currentUserId
    }

    var players: [Player] {
        room.players
    }
}

// MARK: - LoadGameContextUseCase

final class LoadGameContextUseCase: Sendable {

    private let roomRepository: RoomRepository

    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }

    func execute(gameId: String, currentUserId: String) async throws -> GameLoadContext {
        let room = try await roomRepository.getRoom(roomId: gameId)
        return GameLoadContext(room: room, currentUserId: currentUserId)
    }
}
