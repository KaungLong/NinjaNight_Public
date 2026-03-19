//
//  KickPlayerUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - KickPlayerUseCase

final class KickPlayerUseCase: Sendable {

    private let roomRepository: RoomRepository

    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }

    func execute(roomId: String, playerId: String) async throws {
        try await roomRepository.kickPlayer(roomId: roomId, playerId: playerId)
    }
}
