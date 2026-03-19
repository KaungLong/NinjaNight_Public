//
//  CreateRoomUseCase.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - CreateRoomUseCase

/// 建立房間使用案例
final class CreateRoomUseCase: Sendable {
    
    // MARK: - Dependencies
    
    private let roomRepository: RoomRepository
    
    // MARK: - Initialization
    
    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }
    
    // MARK: - Execute
    
    /// 建立房間
    /// - Parameters:
    ///   - hostId: 房主 ID
    ///   - maxPlayers: 最大玩家數 (預設 8)
    /// - Returns: 建立的房間
    func execute(hostId: String, maxPlayers: Int = Constants.Room.defaultMaxPlayers) async throws -> Room {
        // 驗證玩家數量
        guard maxPlayers >= Constants.Game.minPlayers && maxPlayers <= Constants.Game.maxPlayers else {
            throw RoomError.tooManyPlayers
        }
        
        let room = try await roomRepository.createRoom(hostId: hostId, maxPlayers: maxPlayers)
        DomainLog.gameImportant("Room created with code: \(room.roomCode)")
        return room
    }
}
