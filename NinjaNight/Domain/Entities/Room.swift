//
//  Room.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - Room

/// 房間實體
/// 儲存在 Firestore /rooms/{roomId}
nonisolated struct Room: Identifiable, Codable, Sendable, Equatable {
    let id: String
    let hostId: String
    let roomCode: String      // 4位數字邀請碼
    var status: RoomStatus
    var maxPlayers: Int
    var players: [Player]
    let createdAt: Date
    var updatedAt: Date
    
    // MARK: - Initialization
    
    init(
        id: String = UUID().uuidString,
        hostId: String,
        roomCode: String,
        status: RoomStatus = .waiting,
        maxPlayers: Int = 8,
        players: [Player] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.hostId = hostId
        self.roomCode = roomCode
        self.status = status
        self.maxPlayers = maxPlayers
        self.players = players
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Room Extensions

nonisolated extension Room {
    /// 當前玩家數量
    var playerCount: Int {
        players.count
    }
    
    /// 是否已滿
    var isFull: Bool {
        playerCount >= maxPlayers
    }
    
    /// 是否可以開始遊戲 (4-11人)
    var canStartGame: Bool {
        playerCount >= 4 && playerCount <= 11 && allPlayersReady
    }
    
    /// 所有玩家是否已準備
    var allPlayersReady: Bool {
        players.allSatisfy { $0.isReady || $0.isHost }
    }
    
    /// 取得房主
    var host: Player? {
        players.first { $0.isHost }
    }
    
    /// 是否有浪人 (奇數玩家)
    var hasRonin: Bool {
        playerCount % 2 == 1
    }
    
    /// 生成 4 位數房間碼
    static func generateRoomCode() -> String {
        String(format: "%04d", Int.random(in: 0...9999))
    }
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension Room {
    static func mock(
        id: String = UUID().uuidString,
        hostId: String = "host_123",
        playerCount: Int = 4
    ) -> Room {
        var players: [Player] = []
        for i in 0..<playerCount {
            players.append(Player.mock(
                id: "player_\(i)",
                displayName: "Player \(i + 1)",
                isHost: i == 0,
                isReady: true
            ))
        }
        
        return Room(
            id: id,
            hostId: hostId,
            roomCode: generateRoomCode(),
            status: .waiting,
            maxPlayers: 8,
            players: players
        )
    }
}
#endif
