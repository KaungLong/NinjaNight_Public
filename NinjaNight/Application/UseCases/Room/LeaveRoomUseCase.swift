//
//  LeaveRoomUseCase.swift
//  NinjaNight
//

import Foundation

// MARK: - LeaveRoomUseCase

final class LeaveRoomUseCase: Sendable {

    private let roomRepository: RoomRepository

    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }

    func execute(roomId: String, playerId: String) async throws {
        try await roomRepository.leaveRoom(roomId: roomId, playerId: playerId)
    }
}
