//
//  GameState.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - GameState

/// 遊戲狀態
/// 儲存在 Realtime Database /games/{gameId}
nonisolated struct GameState: Codable, Sendable, Equatable {
    var phase: GamePhase
    var subPhase: ActionSubPhase?
    var round: Int
    var countdown: Int
    var players: [Player]
    var discardPile: [NinjaCard]
    var actionHistory: [PlayerAction]
    let startedAt: Date
    var lastUpdate: Date
    
    // MARK: - Initialization
    
    init(
        phase: GamePhase = .waiting,
        subPhase: ActionSubPhase? = nil,
        round: Int = 0,
        countdown: Int = 0,
        players: [Player] = [],
        discardPile: [NinjaCard] = [],
        actionHistory: [PlayerAction] = [],
        startedAt: Date = Date(),
        lastUpdate: Date = Date()
    ) {
        self.phase = phase
        self.subPhase = subPhase
        self.round = round
        self.countdown = countdown
        self.players = players
        self.discardPile = discardPile
        self.actionHistory = actionHistory
        self.startedAt = startedAt
        self.lastUpdate = lastUpdate
    }
}

// MARK: - GameState Extensions

nonisolated extension GameState {
    /// 存活玩家
    var alivePlayers: [Player] {
        players.filter { $0.isAlive }
    }

    /// 死亡玩家
    var deadPlayers: [Player] {
        players.filter { !$0.isAlive }
    }

    /// 蓮花派存活者
    var lotusSurvivors: [Player] {
        alivePlayers.filter { $0.factionCard?.faction == .lotus }
    }

    /// 仙鶴派存活者
    var craneSurvivors: [Player] {
        alivePlayers.filter { $0.factionCard?.faction == .crane }
    }

    /// 浪人是否存活
    var isRoninAlive: Bool {
        alivePlayers.contains { $0.factionCard?.faction == .ronin }
    }
    
    /// 取得指定玩家
    func player(byId id: String) -> Player? {
        players.first { $0.id == id }
    }
    
    /// 取得當前子階段需要行動的玩家
    var playersNeedingAction: [Player] {
        guard let subPhase = subPhase else { return [] }
        
        return alivePlayers.filter { player in
            player.status == .waiting &&
            player.hand.contains { $0.type == subPhase.cardType }
        }
    }
    
    /// 是否所有需要行動的玩家都已行動
    var allActionsCompleted: Bool {
        playersNeedingAction.isEmpty ||
        playersNeedingAction.allSatisfy { $0.status == .acted }
    }
    
    /// 更新玩家狀態
    mutating func updatePlayer(_ player: Player) {
        if let index = players.firstIndex(where: { $0.id == player.id }) {
            players[index] = player
        }
        lastUpdate = Date()
    }
    
    /// 記錄行動
    mutating func recordAction(_ action: PlayerAction) {
        actionHistory.append(action)
        lastUpdate = Date()
    }
    
    /// 進入下一個子階段
    mutating func advanceToNextSubPhase() {
        if let currentSubPhase = subPhase, let next = currentSubPhase.next {
            subPhase = next
            // 重置所有存活玩家狀態為等待
            for i in players.indices where players[i].isAlive {
                players[i].status = .waiting
            }
        } else {
            // 所有子階段完成，進入揭示階段
            phase = .reveal
            subPhase = nil
        }
        lastUpdate = Date()
    }
}

// MARK: - Mock Data

#if DEBUG
nonisolated extension GameState {
    static func mock(
        phase: GamePhase = .action,
        playerCount: Int = 4
    ) -> GameState {
        var players: [Player] = []
        let factionCards = FactionCard.generateDeck(playerCount: playerCount)
        
        for i in 0..<playerCount {
            var player = Player.mock(
                id: "player_\(i)",
                displayName: "Player \(i + 1)",
                isHost: i == 0
            )
            player.factionCard = factionCards[i]
            players.append(player)
        }
        
        return GameState(
            phase: phase,
            subPhase: phase == .action ? .spy : nil,
            round: 1,
            countdown: 30,
            players: players
        )
    }
}
#endif
