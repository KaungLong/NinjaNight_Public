//
//  FirestoreService.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation
@preconcurrency import FirebaseFirestore

// MARK: - FirestoreService

/// Firestore 資料服務
/// 處理房間和玩家相關的 Firestore 操作
nonisolated final class FirestoreService: Sendable {
    
    // MARK: - Properties
    
    private let db = Firestore.firestore()
    
    private enum Collections {
        static let rooms = "rooms"
        static let players = "players"
        static let appConfig = "appConfig"
    }
    
    // MARK: - Initialization
    
    init() {
        Logger.info("FirestoreService initialized")
    }
    
    // MARK: - Room Operations

    /// 讀取遠端 app 設定（/appConfig/latest）
    func fetchLatestAppConfig() async throws -> [String: Any]? {
        let document = try await db.collection(Collections.appConfig)
            .document("latest")
            .getDocument()

        guard document.exists else {
            Logger.database("App config not found at /appConfig/latest")
            return nil
        }

        return document.data()
    }

    /// 寫入遠端 app 設定（/appConfig/latest）
    func setLatestAppConfig(_ data: [String: Any], merge: Bool = false) async throws {
        try await db.collection(Collections.appConfig)
            .document("latest")
            .setData(data, merge: merge)
        Logger.database("App config written to /appConfig/latest")
    }
    
    /// 建立房間
    func createRoom(_ room: Room) async throws {
        let data = encodeRoom(room)
        try await db.collection(Collections.rooms).document(room.id).setData(data)
        Logger.database("Room created: \(room.id)")
    }
    
    /// 取得房間
    func getRoom(roomId: String) async throws -> Room? {
        let document = try await db.collection(Collections.rooms).document(roomId).getDocument()
        
        guard document.exists, let data = document.data() else {
            Logger.database("Room not found: \(roomId)")
            return nil
        }
        
        return decodeRoom(from: data, id: roomId)
    }
    
    /// 透過房間碼查詢房間
    func findRoom(byCode roomCode: String) async throws -> Room? {
        let query = db.collection(Collections.rooms)
            .whereField("roomCode", isEqualTo: roomCode)
            .whereField("status", isEqualTo: RoomStatus.waiting.rawValue)
            .limit(to: 1)
        
        let snapshot = try await query.getDocuments()
        
        guard let document = snapshot.documents.first else {
            Logger.database("Room not found by code: \(roomCode)")
            return nil
        }
        
        return decodeRoom(from: document.data(), id: document.documentID)
    }
    
    /// 更新房間
    func updateRoom(_ room: Room) async throws {
        let data = encodeRoom(room)
        try await db.collection(Collections.rooms).document(room.id).setData(data, merge: true)
        Logger.database("Room updated: \(room.id)")
    }

    /// 轉移房主（Host failover）
    func transferRoomHost(roomId: String, from oldHostId: String, to newHostId: String) async throws {
        let roomRef = db.collection(Collections.rooms).document(roomId)
        let oldHostRef = roomRef.collection(Collections.players).document(oldHostId)
        let newHostRef = roomRef.collection(Collections.players).document(newHostId)

        let batch = db.batch()
        batch.setData([
            "hostId": newHostId,
            "updatedAt": Timestamp(date: Date())
        ], forDocument: roomRef, merge: true)

        batch.setData([
            "isHost": false
        ], forDocument: oldHostRef, merge: true)

        batch.setData([
            "isHost": true
        ], forDocument: newHostRef, merge: true)

        try await batch.commit()
        Logger.database("Room host transferred: \(roomId) \(oldHostId) -> \(newHostId)")
    }
    
    /// 刪除房間
    func deleteRoom(roomId: String) async throws {
        // 先刪除所有玩家子集合
        let playersSnapshot = try await db.collection(Collections.rooms)
            .document(roomId)
            .collection(Collections.players)
            .getDocuments()
        
        for doc in playersSnapshot.documents {
            try await doc.reference.delete()
        }
        
        // 刪除房間
        try await db.collection(Collections.rooms).document(roomId).delete()
        Logger.database("Room deleted: \(roomId)")
    }
    
    /// 監聯房間變化（包括刪除）
    func observeRoom(roomId: String) -> AsyncStream<Room?> {
        AsyncStream { continuation in
            let listener = db.collection(Collections.rooms).document(roomId)
                .addSnapshotListener { [weak self] snapshot, error in
                    if let error = error {
                        Logger.error(error, message: "Error observing room", category: .database)
                        return
                    }
                    
                    // 房間被刪除
                    guard let snapshot = snapshot, snapshot.exists else {
                        Logger.database("Room deleted or not found: \(roomId)")
                        continuation.yield(nil)
                        return
                    }
                    
                    guard let data = snapshot.data(),
                          let room = self?.decodeRoom(from: data, id: roomId) else {
                        return
                    }
                    
                    continuation.yield(room)
                }
            
            continuation.onTermination = { @Sendable _ in
                listener.remove()
            }
        }
    }
    
    // MARK: - Player Operations
    
    /// 添加玩家到房間
    func addPlayer(roomId: String, player: Player) async throws {
        let data = encodePlayer(player)
        try await db.collection(Collections.rooms)
            .document(roomId)
            .collection(Collections.players)
            .document(player.id)
            .setData(data)
        Logger.database("Player added to room \(roomId): \(player.id)")
    }
    
    /// 移除房間玩家
    func removePlayer(roomId: String, playerId: String) async throws {
        try await db.collection(Collections.rooms)
            .document(roomId)
            .collection(Collections.players)
            .document(playerId)
            .delete()
        Logger.database("Player removed from room \(roomId): \(playerId)")
    }
    
    /// 更新玩家狀態
    func updatePlayer(roomId: String, player: Player) async throws {
        let data = encodePlayer(player)
        try await db.collection(Collections.rooms)
            .document(roomId)
            .collection(Collections.players)
            .document(player.id)
            .setData(data, merge: true)
        Logger.database("Player updated in room \(roomId): \(player.id)")
    }
    
    /// 取得房間所有玩家
    func getPlayers(roomId: String, forceServer: Bool = false) async throws -> [Player] {
        let query = db.collection(Collections.rooms)
            .document(roomId)
            .collection(Collections.players)
        let snapshot = forceServer
            ? try await query.getDocuments(source: .server)
            : try await query.getDocuments()

        return snapshot.documents.compactMap { doc in
            decodePlayer(from: doc.data(), id: doc.documentID)
        }
    }
    
    /// 監聽房間玩家變化
    func observePlayers(roomId: String) -> AsyncStream<[Player]> {
        AsyncStream { [weak self] continuation in
            let listener = self?.db.collection(Collections.rooms)
                .document(roomId)
                .collection(Collections.players)
                .addSnapshotListener { snapshot, error in
                    if let error = error {
                        Logger.error(error, message: "Error observing players", category: .database)
                        return
                    }
                    
                    let players = snapshot?.documents.compactMap { doc in
                        self?.decodePlayer(from: doc.data(), id: doc.documentID)
                    } ?? []
                    
                    continuation.yield(players)
                }
            
            continuation.onTermination = { @Sendable _ in
                listener?.remove()
            }
        }
    }
    
    // MARK: - Encoding
    
    private func encodeRoom(_ room: Room) -> [String: Any] {
        [
            "id": room.id,
            "hostId": room.hostId,
            "roomCode": room.roomCode,
            "maxPlayers": room.maxPlayers,
            "status": room.status.rawValue,
            "createdAt": room.createdAt,
            "updatedAt": room.updatedAt
        ]
    }
    
    private func encodePlayer(_ player: Player) -> [String: Any] {
        [
            "id": player.id,
            "userId": player.userId,
            "displayName": player.displayName,
            "isHost": player.isHost,
            "isReady": player.isReady,
            "isAlive": player.isAlive,
            "honorPoints": player.honorPoints,
            "status": player.status.rawValue,
            "lastSeen": Timestamp(date: player.lastSeen)
        ]
    }
    
    // MARK: - Decoding
    
    private func decodeRoom(from data: [String: Any], id: String) -> Room? {
        guard let hostId = data["hostId"] as? String,
              let roomCode = data["roomCode"] as? String else {
            return nil
        }
        
        let maxPlayers = data["maxPlayers"] as? Int ?? 6
        let statusString = data["status"] as? String ?? RoomStatus.waiting.rawValue
        let status = RoomStatus(rawValue: statusString) ?? .waiting
        
        let createdAt: Date
        if let timestamp = data["createdAt"] as? Timestamp {
            createdAt = timestamp.dateValue()
        } else {
            createdAt = Date()
        }
        
        let updatedAt: Date
        if let timestamp = data["updatedAt"] as? Timestamp {
            updatedAt = timestamp.dateValue()
        } else {
            updatedAt = Date()
        }
        
        return Room(
            id: id,
            hostId: hostId,
            roomCode: roomCode,
            status: status,
            maxPlayers: maxPlayers,
            players: [],  // Players are loaded separately from subcollection
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
    
    private func decodePlayer(from data: [String: Any], id: String) -> Player? {
        guard let userId = data["userId"] as? String,
              let displayName = data["displayName"] as? String else {
            return nil
        }
        
        let isHost = data["isHost"] as? Bool ?? false
        let isReady = data["isReady"] as? Bool ?? false
        let isAlive = data["isAlive"] as? Bool ?? true
        let honorPoints = data["honorPoints"] as? Int ?? 0
        let statusString = data["status"] as? String ?? PlayerStatus.waiting.rawValue
        let status = PlayerStatus(rawValue: statusString) ?? .waiting
        let lastSeen: Date = (data["lastSeen"] as? Timestamp)?.dateValue() ?? Date()
        
        return Player(
            id: id,
            userId: userId,
            displayName: displayName,
            isHost: isHost,
            isReady: isReady,
            factionCard: nil,
            hand: [],
            isAlive: isAlive,
            honorPoints: honorPoints,
            status: status,
            lastSeen: lastSeen
        )
    }
    
    // MARK: - Heartbeat
    
    /// 更新玩家心跳
    func updateHeartbeat(roomId: String, playerId: String) async throws {
        try await db.collection(Collections.rooms)
            .document(roomId)
            .collection(Collections.players)
            .document(playerId)
            .updateData([
                "lastSeen": Timestamp(date: Date())
            ])
    }
}
