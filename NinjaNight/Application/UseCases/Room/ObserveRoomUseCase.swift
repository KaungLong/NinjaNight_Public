//
//  ObserveRoomUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - ObserveRoomUseCase

final class ObserveRoomUseCase: Sendable {

    private let roomRepository: RoomRepository

    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }

    func load(roomId: String) async throws -> Room {
        try await roomRepository.getRoom(roomId: roomId)
    }

    func observeRoom(roomId: String) -> AsyncStream<Room?> {
        roomRepository.observeRoom(roomId: roomId)
    }

    func observePlayers(roomId: String) -> AsyncStream<[Player]> {
        roomRepository.observePlayers(roomId: roomId)
    }
}
