//
//  CreateRoomUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - CreateRoomUseCase

final class CreateRoomUseCase: Sendable {

    private let roomRepository: RoomRepository

    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }

    func execute(host: Player, maxPlayers: Int = Constants.Room.defaultMaxPlayers) async throws -> Room {
        guard maxPlayers >= Constants.Game.minPlayers && maxPlayers <= Constants.Game.maxPlayers else {
            throw RoomError.tooManyPlayers
        }

        let room = try await roomRepository.createRoom(host: host, maxPlayers: maxPlayers)
        DomainLog.gameImportant("Room created with code: \(room.roomCode)")
        return room
    }
}
