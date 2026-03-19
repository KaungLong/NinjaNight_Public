//
//  RoomRepository.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - RoomRepository Protocol

/// 房間 Repository 協議
/// 定義所有房間相關的資料操作 (Firestore)
protocol RoomRepository: Sendable {
    
    // MARK: - Room CRUD
    
    /// 建立房間
    /// - Parameters:
    ///   - hostId: 房主 ID
    ///   - maxPlayers: 最大玩家數
    /// - Returns: 建立的房間
    func createRoom(hostId: String, maxPlayers: Int) async throws -> Room
    
    /// 透過房間碼加入房間
    /// - Parameters:
    ///   - roomCode: 4 位數房間碼
    ///   - player: 要加入的玩家
    /// - Returns: 加入的房間
    func joinRoom(roomCode: String, player: Player) async throws -> Room
    
    /// 離開房間
    /// - Parameters:
    ///   - roomId: 房間 ID
    ///   - playerId: 玩家 ID
    func leaveRoom(roomId: String, playerId: String) async throws
    
    /// 關閉房間
    /// - Parameter roomId: 房間 ID
    func closeRoom(roomId: String) async throws
    
    /// 取得房間資訊
    /// - Parameter roomId: 房間 ID
    /// - Returns: 房間資訊
    func getRoom(roomId: String) async throws -> Room
    
    /// 透過房間碼查詢房間
    /// - Parameter roomCode: 4 位數房間碼
    /// - Returns: 房間資訊
    func findRoom(byCode roomCode: String) async throws -> Room?
    
    // MARK: - Player Operations
    
    /// 更新玩家準備狀態
    /// - Parameters:
    ///   - roomId: 房間 ID
    ///   - playerId: 玩家 ID
    ///   - isReady: 準備狀態
    func updatePlayerReady(roomId: String, playerId: String, isReady: Bool) async throws
    
    /// 踢出玩家
    /// - Parameters:
    ///   - roomId: 房間 ID
    ///   - playerId: 要踢出的玩家 ID
    func kickPlayer(roomId: String, playerId: String) async throws
    
    // MARK: - Room State
    
    /// 更新房間狀態
    /// - Parameters:
    ///   - roomId: 房間 ID
    ///   - status: 新狀態
    func updateRoomStatus(roomId: String, status: RoomStatus) async throws
    
    // MARK: - Observation
    
    /// 監聽房間變化（包括刪除）
    /// - Parameter roomId: 房間 ID
    /// - Returns: 房間狀態的 AsyncStream，nil 表示房間被刪除
    func observeRoom(roomId: String) -> AsyncStream<Room?>
    
    /// 監聽房間玩家變化
    /// - Parameter roomId: 房間 ID
    /// - Returns: 玩家列表的 AsyncStream
    func observePlayers(roomId: String) -> AsyncStream<[Player]>
}

// MARK: - RoomError

/// 房間相關錯誤
enum RoomError: Error, LocalizedError, Sendable {
    case roomNotFound
    case roomFull
    case roomClosed
    case invalidRoomCode
    case alreadyInRoom
    case notInRoom
    case notHost
    case insufficientPlayers
    case tooManyPlayers
    case networkError
    case createFailed(String)
    case joinFailed(String)
    case unknown(Error)
    
    var errorDescription: String? {
        switch self {
        case .roomNotFound:
            return "找不到房間"
        case .roomFull:
            return "房間已滿"
        case .roomClosed:
            return "房間已關閉"
        case .invalidRoomCode:
            return "無效的房間碼"
        case .alreadyInRoom:
            return "已在房間中"
        case .notInRoom:
            return "不在房間中"
        case .notHost:
            return "只有房主可以執行此操作"
        case .insufficientPlayers:
            return "玩家人數不足（至少需要 4 人）"
        case .tooManyPlayers:
            return "玩家人數過多（最多 11 人）"
        case .networkError:
            return "網路連線錯誤"
        case .createFailed(let reason):
            return "建立房間失敗：\(reason)"
        case .joinFailed(let reason):
            return "加入房間失敗：\(reason)"
        case .unknown(let error):
            return "未知錯誤：\(error.localizedDescription)"
        }
    }
}
