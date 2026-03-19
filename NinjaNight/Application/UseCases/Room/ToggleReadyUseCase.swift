//
//  ToggleReadyUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - ToggleReadyUseCase

final class ToggleReadyUseCase: Sendable {

    private let roomRepository: RoomRepository

    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }

    func execute(roomId: String, playerId: String, isReady: Bool) async throws {
        try await roomRepository.updatePlayerReady(roomId: roomId, playerId: playerId, isReady: isReady)
    }
}
