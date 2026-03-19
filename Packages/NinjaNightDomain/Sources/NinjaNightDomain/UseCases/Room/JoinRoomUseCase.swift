//
//  JoinRoomUseCase.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - JoinRoomUseCase

/// 加入房間使用案例
final class JoinRoomUseCase: Sendable {
    
    // MARK: - Dependencies
    
    private let roomRepository: RoomRepository
    
    // MARK: - Initialization
    
    init(roomRepository: RoomRepository) {
        self.roomRepository = roomRepository
    }
    
    // MARK: - Execute
    
    /// 加入房間
    /// - Parameters:
    ///   - roomCode: 4 位數房間碼
    ///   - player: 要加入的玩家
    /// - Returns: 加入的房間
    func execute(roomCode: String, player: Player) async throws -> Room {
        // 驗證房間碼格式
        guard roomCode.count == Constants.Room.codeLength,
              roomCode.allSatisfy({ $0.isNumber }) else {
            throw RoomError.invalidRoomCode
        }
        
        let room = try await roomRepository.joinRoom(roomCode: roomCode, player: player)
        DomainLog.gameImportant("Player \(player.displayName) joined room: \(roomCode)")
        return room
    }
}
