//
//  GameRepository.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - GameRepository Protocol

/// 遊戲 Repository 協議
/// 定義所有遊戲相關的資料操作 (Realtime Database)
protocol GameRepository: Sendable {
    
    // MARK: - Game Lifecycle
    
    /// 開始遊戲
    /// - Parameter room: 房間資訊
    /// - Returns: 建立完成的遊戲資訊
    func startGame(room: Room) async throws -> StartedGame
    
    /// 結束遊戲
    /// - Parameter gameId: 遊戲 ID
    func endGame(gameId: String) async throws
    
    /// 取得遊戲狀態
    /// - Parameter gameId: 遊戲 ID
    /// - Returns: 當前遊戲狀態
    func getGameState(gameId: String) async throws -> GameState
    
    // MARK: - Phase Control
    
    /// 更新遊戲階段
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - phase: 新階段
    func updatePhase(gameId: String, phase: GamePhase) async throws
    
    /// 更新行動子階段
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - subPhase: 新子階段
    func updateSubPhase(gameId: String, subPhase: ActionSubPhase) async throws
    
    /// 更新倒數計時
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - countdown: 剩餘秒數
    func updateCountdown(gameId: String, countdown: Int) async throws
    
    // MARK: - Player State
    
    /// 更新玩家狀態
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - player: 玩家資訊
    func updatePlayer(gameId: String, player: Player) async throws
    
    /// 設定玩家的流派牌
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - playerId: 玩家 ID
    ///   - factionCard: 流派牌
    func setFactionCard(gameId: String, playerId: String, factionCard: FactionCard) async throws
    
    /// 設定玩家的手牌
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - playerId: 玩家 ID
    ///   - hand: 手牌
    func setPlayerHand(gameId: String, playerId: String, hand: [NinjaCard]) async throws
    
    /// 標記玩家死亡
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - playerId: 玩家 ID
    func killPlayer(gameId: String, playerId: String) async throws
    
    // MARK: - Actions
    
    /// 提交玩家行動
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - action: 玩家行動
    func submitAction(gameId: String, action: PlayerAction) async throws
    
    /// 取得當前回合的行動記錄
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - round: 回合數
    /// - Returns: 行動記錄列表
    func getActions(gameId: String, round: Int) async throws -> [PlayerAction]
    
    // MARK: - Observation
    
    /// 監聽遊戲狀態變化
    /// - Parameter gameId: 遊戲 ID
    /// - Returns: 遊戲狀態的 AsyncStream
    func observeGameState(gameId: String) -> AsyncStream<GameState>
    
    /// 監聽玩家狀態變化
    /// - Parameter gameId: 遊戲 ID
    /// - Returns: 玩家列表的 AsyncStream
    func observePlayers(gameId: String) -> AsyncStream<[Player]>
    
    /// 監聽行動提交
    /// - Parameters:
    ///   - gameId: 遊戲 ID
    ///   - subPhase: 子階段
    /// - Returns: 行動的 AsyncStream
    func observeActions(gameId: String, subPhase: ActionSubPhase) -> AsyncStream<PlayerAction>
}

// MARK: - StartedGame

struct StartedGame: Sendable, Equatable {
    let gameId: String
    let initialState: GameState
}

// MARK: - GameError

/// 遊戲相關錯誤
enum GameError: Error, LocalizedError, Sendable {
    case gameNotFound
    case invalidPhase
    case invalidAction
    case playerNotFound
    case playerDead
    case targetNotFound
    case targetDead
    case alreadyActed
    case timeout
    case syncError
    case networkError
    case unknown(Error)
    
    var errorDescription: String? {
        switch self {
        case .gameNotFound:
            return "找不到遊戲"
        case .invalidPhase:
            return "目前階段無法執行此操作"
        case .invalidAction:
            return "無效的行動"
        case .playerNotFound:
            return "找不到玩家"
        case .playerDead:
            return "玩家已死亡"
        case .targetNotFound:
            return "找不到目標玩家"
        case .targetDead:
            return "目標玩家已死亡"
        case .alreadyActed:
            return "本階段已行動過"
        case .timeout:
            return "操作逾時"
        case .syncError:
            return "同步錯誤"
        case .networkError:
            return "網路連線錯誤"
        case .unknown(let error):
            return "未知錯誤：\(error.localizedDescription)"
        }
    }
}
