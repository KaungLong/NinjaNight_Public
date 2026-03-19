//
//  GameEngine.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - GameEngine

/// 遊戲引擎
/// 使用 Actor 保護遊戲狀態的並發存取
nonisolated actor GameEngine {
    
    // MARK: - Dependencies
    
    private let winConditionChecker: WinConditionChecker
    
    // MARK: - State
    
    private var state: GameState?
    
    // MARK: - Initialization
    
    init(winConditionChecker: WinConditionChecker) {
        self.winConditionChecker = winConditionChecker
        DomainLog.game("GameEngine initialized")
    }
    
    // MARK: - Game Setup
    
    /// 初始化遊戲
    func initializeGame(players: [Player], readyCountdown: Int) async -> GameState {
        var gamePlayers = players
        let factionCards = FactionCard.generateDeck(playerCount: players.count)

        // 分配流派牌
        for i in gamePlayers.indices {
            gamePlayers[i].factionCard = factionCards[i]
        }

        let state = GameState(
            phase: .dealing,
            round: 1,
            countdown: readyCountdown,
            players: gamePlayers
        )
        
        self.state = state
        DomainLog.game("Game initialized with \(players.count) players")
        return state
    }
    
    /// 準備流派牌
    func prepareFactionCards(playerCount: Int) -> [FactionCard] {
        FactionCard.generateDeck(playerCount: playerCount)
    }
    
    // MARK: - Phase Control
    
    /// 取得當前遊戲狀態
    func getState() -> GameState? {
        state
    }
    
    /// 更新遊戲階段
    func updatePhase(_ phase: GamePhase) {
        state?.phase = phase
        DomainLog.game("Phase updated to: \(phase.rawValue)")
    }

    /// 更新遊戲狀態
    func updateState(_ newState: GameState) {
        state = newState
        DomainLog.game("Game state updated")
    }
    
    /// 進入行動階段
    func startActionPhase() {
        state?.phase = .action
        state?.subPhase = .spy
        DomainLog.game("Action phase started")
    }
    
    /// 進入下一個行動子階段
    func advanceSubPhase() {
        state?.advanceToNextSubPhase()
    }
    
    // MARK: - Action Processing
    
    /// 處理玩家行動
    func processAction(_ action: PlayerAction) async -> ActionResult {
        guard var currentState = state else {
            return ActionResult(success: false, description: "遊戲尚未開始")
        }
        
        guard currentState.phase == .action else {
            return ActionResult(success: false, description: "目前不在行動階段")
        }
        
        guard currentState.subPhase == action.subPhase else {
            return ActionResult(success: false, description: "目前不是 \(action.cardType.displayName) 階段")
        }
        
        // 記錄行動
        currentState.recordAction(action)
        
        // 更新玩家狀態
        if var player = currentState.player(byId: action.playerId) {
            player.status = .acted
            currentState.updatePlayer(player)
        }
        
        state = currentState
        
        let result = ActionResult(
            success: true,
            description: "成功執行 \(action.cardType.displayName)"
        )
        
        DomainLog.game("Action processed: \(action.cardType.displayName) by \(action.playerId)")
        return result
    }
    
    // MARK: - Win Condition
    
    /// 檢查勝負
    func checkWinCondition() -> Faction? {
        guard let currentState = state else { return nil }
        
        // 先檢查首腦牌
        if let winner = winConditionChecker.checkMastermindVictory(
            players: currentState.players
        ) {
            DomainLog.game("Mastermind victory: \(winner.rawValue)")
            return winner
        }
        
        // 比較最小數字
        let lotusNumbers = currentState.lotusSurvivors.compactMap { $0.factionNumber }
        let craneNumbers = currentState.craneSurvivors.compactMap { $0.factionNumber }
        
        let winner = winConditionChecker.determineWinner(
            lotusSurvivors: lotusNumbers,
            craneSurvivors: craneNumbers
        )
        
        DomainLog.game("Winner determined: \(winner.rawValue)")
        return winner
    }
    
    /// 檢查浪人勝利
    func checkRoninVictory() -> Bool {
        guard let currentState = state else { return false }
        return winConditionChecker.checkRoninVictory(players: currentState.players)
    }

    /// 根據指定狀態判定勝負
    /// - Parameter state: 遊戲狀態
    /// - Returns: 獲勝陣營
    func determineWinner(state: GameState) -> Faction {
        // 先檢查首腦牌
        if let winner = winConditionChecker.checkMastermindVictory(players: state.players) {
            DomainLog.game("Mastermind victory: \(winner.rawValue)")
            return winner
        }

        // 比較存活人數和最小數字
        let lotusNumbers = state.lotusSurvivors.compactMap { $0.factionNumber }
        let craneNumbers = state.craneSurvivors.compactMap { $0.factionNumber }

        let winner = winConditionChecker.determineWinner(
            lotusSurvivors: lotusNumbers,
            craneSurvivors: craneNumbers
        )

        DomainLog.game("Winner determined: \(winner.rawValue)")
        return winner
    }
}
