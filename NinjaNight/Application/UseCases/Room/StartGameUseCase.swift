//
//  StartGameUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - StartGameUseCase

final class StartGameUseCase: Sendable {

    private let roomRepository: RoomRepository
    private let gameRepository: GameRepository

    init(roomRepository: RoomRepository, gameRepository: GameRepository) {
        self.roomRepository = roomRepository
        self.gameRepository = gameRepository
    }

    func execute(roomId: String) async throws -> String {
        let room = try await roomRepository.getRoom(roomId: roomId)
        guard room.canStartGame else {
            throw RoomError.insufficientPlayers
        }

        let startedGame = try await gameRepository.startGame(room: room)
        try await roomRepository.updateRoomStatus(roomId: roomId, status: .playing)
        return startedGame.gameId
    }
}
