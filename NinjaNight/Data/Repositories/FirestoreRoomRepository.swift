//
//  FirestoreRoomRepository.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - FirestoreRoomRepository

/// Firestore 房間 Repository 實作
final class FirestoreRoomRepository: RoomRepository, @unchecked Sendable {
    
    // MARK: - Dependencies
    
    private let firestoreService: FirestoreService
    
    // MARK: - Initialization
    
    init(firestoreService: FirestoreService) {
        self.firestoreService = firestoreService
        Logger.info("FirestoreRoomRepository initialized")
    }
    
    // MARK: - RoomRepository
    
    func createRoom(host: Player, maxPlayers: Int) async throws -> Room {
        // 建立房間
        let room = Room(
            hostId: host.id,
            roomCode: Room.generateRoomCode(),
            maxPlayers: maxPlayers
        )
        
        try await firestoreService.createRoom(room)

        try await firestoreService.addPlayer(roomId: room.id, player: host)
        
        Logger.info("Room created with host: \(room.id)")
        return room
    }
    
    func joinRoom(roomCode: String, player: Player) async throws -> Room {
        guard let room = try await firestoreService.findRoom(byCode: roomCode) else {
            throw RoomError.roomNotFound
        }
        
        guard room.status == .waiting else {
            throw RoomError.roomClosed
        }
        
        // 取得目前玩家數量
        let existingPlayers = try await firestoreService.getPlayers(roomId: room.id)
        
        // 檢查是否已在房間中 (支援重新加入)
        if let existingPlayer = existingPlayers.first(where: { $0.id == player.id }) {
            // 玩家已存在，更新 lastSeen 並返回房間（支援重新連線）
            var updatedPlayer = existingPlayer
            updatedPlayer.lastSeen = Date()
            try await firestoreService.updatePlayer(roomId: room.id, player: updatedPlayer)
            Logger.info("Player \(player.id) rejoined room: \(room.id)")
            
            var roomWithPlayers = room
            roomWithPlayers.players = existingPlayers
            return roomWithPlayers
        }
        
        guard existingPlayers.count < room.maxPlayers else {
            throw RoomError.roomFull
        }
        
        try await firestoreService.addPlayer(roomId: room.id, player: player)
        
        Logger.info("Player \(player.id) joined room: \(room.id)")
        return room
    }
    
    func leaveRoom(roomId: String, playerId: String) async throws {
        // 取得房間資訊
        guard let room = try await firestoreService.getRoom(roomId: roomId) else {
            throw RoomError.roomNotFound
        }

        let players = try await firestoreService.getPlayers(roomId: roomId)
        
        // 如果是 host 離開：
        // - waiting / finished: 維持既有行為，關閉房間
        // - playing: 不直接關房，改為轉移 host 後移除該玩家
        if room.hostId == playerId {
            if room.status == .playing {
                let remainingPlayers = players.filter { $0.id != playerId }
                guard !remainingPlayers.isEmpty else {
                    try await closeRoom(roomId: roomId)
                    Logger.warning("⚠️ Host left during playing with no remaining players, room closed: \(roomId)")
                    return
                }

                let preferred = remainingPlayers
                    .filter { !$0.id.hasPrefix("mock_") }
                    .sorted { lhs, rhs in
                        if lhs.lastSeen != rhs.lastSeen {
                            return lhs.lastSeen > rhs.lastSeen
                        }
                        return lhs.id < rhs.id
                    }
                let fallback = remainingPlayers.sorted { $0.id < $1.id }

                guard let nextHost = preferred.first ?? fallback.first else {
                    try await closeRoom(roomId: roomId)
                    return
                }

                try await firestoreService.transferRoomHost(
                    roomId: roomId,
                    from: playerId,
                    to: nextHost.id
                )
                try await firestoreService.removePlayer(roomId: roomId, playerId: playerId)

                Logger.info("Host left during playing; transferred host to \(nextHost.id) and removed \(playerId)")
            } else {
                try await closeRoom(roomId: roomId)
            }
        } else {
            try await firestoreService.removePlayer(roomId: roomId, playerId: playerId)
        }
        
        Logger.info("Player \(playerId) left room: \(roomId)")
    }
    
    func closeRoom(roomId: String) async throws {
        try await firestoreService.deleteRoom(roomId: roomId)
        Logger.info("Room closed: \(roomId)")
    }
    
    func getRoom(roomId: String) async throws -> Room {
        guard var room = try await firestoreService.getRoom(roomId: roomId) else {
            throw RoomError.roomNotFound
        }

        // 載入玩家（優先從 server 讀取，避免快取返回不完整的玩家列表）
        let players: [Player]
        do {
            players = try await firestoreService.getPlayers(roomId: roomId, forceServer: true)
        } catch {
            Logger.warning("⚠️ Failed to fetch players from server, falling back to cache: \(error.localizedDescription)")
            players = try await firestoreService.getPlayers(roomId: roomId)
        }
        room.players = players

        return room
    }
    
    func findRoom(byCode roomCode: String) async throws -> Room? {
        guard var room = try await firestoreService.findRoom(byCode: roomCode) else {
            return nil
        }
        
        // 載入玩家
        let players = try await firestoreService.getPlayers(roomId: room.id)
        room.players = players
        
        return room
    }
    
    func updatePlayerReady(roomId: String, playerId: String, isReady: Bool) async throws {
        let players = try await firestoreService.getPlayers(roomId: roomId)
        
        guard var player = players.first(where: { $0.id == playerId }) else {
            throw RoomError.notInRoom
        }
        
        player.isReady = isReady
        try await firestoreService.updatePlayer(roomId: roomId, player: player)
        
        Logger.info("Player \(playerId) ready: \(isReady)")
    }
    
    func kickPlayer(roomId: String, playerId: String) async throws {
        try await firestoreService.removePlayer(roomId: roomId, playerId: playerId)
        Logger.info("Player kicked: \(playerId)")
    }
    
    func updateRoomStatus(roomId: String, status: RoomStatus) async throws {
        guard var room = try await firestoreService.getRoom(roomId: roomId) else {
            throw RoomError.roomNotFound
        }
        
        room.status = status
        try await firestoreService.updateRoom(room)
        
        Logger.info("Room status updated: \(status.rawValue)")
    }
    
    func observeRoom(roomId: String) -> AsyncStream<Room?> {
        firestoreService.observeRoom(roomId: roomId)
    }
    
    func observePlayers(roomId: String) -> AsyncStream<[Player]> {
        firestoreService.observePlayers(roomId: roomId)
    }
}
