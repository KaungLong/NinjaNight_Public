//
//  GameLogEntry+PhaseEvents.swift
//  NinjaNight
//
//  階段 / 草稿 / 連線事件 Log factory methods
//

import Foundation

nonisolated extension GameLogEntry {

    // MARK: - Phase Logs

    /// 階段開始 Log
    static func phaseStarted(phase: String) -> GameLogEntry {
        GameLogEntry(
            type: .phaseStarted,
            actorId: "system",
            actorName: "系統",
            message: "進入\(phase)",
            isHighlight: false
        )
    }

    /// 流派確認 Log（只有自己能看，遊戲結束後全體可見）
    static func factionReceived(
        playerId: String,
        playerName: String,
        faction: PlayerFaction
    ) -> GameLogEntry {
        let privateMsg = "\(playerName) 的流派為\(faction.displayName)"
        return GameLogEntry(
            type: .factionReceived,
            actorId: playerId,
            actorName: playerName,
            publicMessage: "",
            privateMessage: privateMsg,
            visibleToPlayerIds: [playerId],
            isHighlight: false
        )
    }

    /// 玩家確認流派 Log（公開，所有人可見）
    static func factionConfirmed(
        playerId: String,
        playerName: String
    ) -> GameLogEntry {
        GameLogEntry(
            type: .factionConfirmed,
            actorId: playerId,
            actorName: playerName,
            message: "\(playerName) 已確認流派",
            isHighlight: false
        )
    }

    /// 階段結束 Log
    static func phaseEnded(phase: String) -> GameLogEntry {
        GameLogEntry(
            type: .phaseEnded,
            actorId: "system",
            actorName: "系統",
            message: "\(phase)階段結束",
            isHighlight: false
        )
    }

    /// 遊戲結束摘要 Log
    static func gameFinished(summary: String, round: Int) -> GameLogEntry {
        GameLogEntry(
            type: .gameFinished,
            actorId: "system",
            actorName: "系統",
            publicMessage: summary,
            isHighlight: true,
            round: round
        )
    }

    /// 玩家連線狀態變更（全體可見）
    static func playerConnectionChanged(
        playerId: String,
        playerName: String,
        isConnected: Bool
    ) -> GameLogEntry {
        GameLogEntry(
            type: .playerConnectionChanged,
            actorId: playerId,
            actorName: playerName,
            publicMessage: isConnected
                ? "\(playerName) 已重新連線"
                : "\(playerName) 連線中斷",
            isHighlight: true
        )
    }

    // MARK: - Draft Logs

    /// 輪抽保留卡牌（僅自己可見）
    static func draftKept(
        playerId: String,
        playerName: String,
        cardName: String,
        round: Int
    ) -> GameLogEntry {
        GameLogEntry(
            type: .draftKept,
            actorId: playerId,
            actorName: playerName,
            publicMessage: "",
            privateMessage: "第 \(round) 輪保留了 \(cardName)",
            visibleToPlayerIds: [playerId],
            isHighlight: false
        )
    }

    /// 傳牌完成（公開，不含卡片內容）
    static func draftPassed(
        playerId: String,
        playerName: String,
        targetName: String,
        cardCount: Int,
        round: Int
    ) -> GameLogEntry {
        GameLogEntry(
            type: .draftPassed,
            actorId: playerId,
            actorName: playerName,
            message: "\(playerName) 將 \(cardCount) 張牌傳給 \(targetName)",
            isHighlight: false
        )
    }

    /// 收到上家傳牌（僅自己可見）
    static func draftReceived(
        playerId: String,
        playerName: String,
        sourceName: String,
        cardCount: Int
    ) -> GameLogEntry {
        GameLogEntry(
            type: .draftReceived,
            actorId: playerId,
            actorName: playerName,
            publicMessage: "",
            privateMessage: "收到來自 \(sourceName) 的 \(cardCount) 張牌",
            visibleToPlayerIds: [playerId],
            isHighlight: false
        )
    }
}
