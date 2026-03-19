//
//  JoinRoomUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - JoinRoomUseCase

final class JoinRoomUseCase: Sendable {

    private let roomRepository: RoomRepository

    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }

    func execute(roomCode: String, player: Player) async throws -> Room {
        guard roomCode.count == Constants.Room.codeLength,
              roomCode.allSatisfy({ $0.isNumber }) else {
            throw RoomError.invalidRoomCode
        }

        let room = try await roomRepository.joinRoom(roomCode: roomCode, player: player)
        DomainLog.gameImportant("Player \(player.displayName) joined room: \(roomCode)")
        return room
    }
}
