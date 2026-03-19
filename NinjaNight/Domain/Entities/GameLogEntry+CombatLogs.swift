//
//  GameLogEntry+CombatLogs.swift
//  NinjaNight
//
//  戰鬥結果 / 上忍 / 輪次 / Debug Log factory methods
//

import Foundation

nonisolated extension GameLogEntry {

    // MARK: - Counter / Attack Result Logs

    /// 攻擊結果 log（含反制結果）
    static func attackResult(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        description: String
    ) -> GameLogEntry {
        GameLogEntry(
            type: .attackLaunched,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            publicMessage: description,
            isHighlight: true
        )
    }

    // MARK: - Jonin Logs

    /// 上忍放過目標 log
    static func joninSpared(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String
    ) -> GameLogEntry {
        GameLogEntry(
            type: .factionViewed,
            actorId: actorId,
            actorName: actorName,
            targetIds: [targetId],
            targetNames: [targetName],
            publicMessage: "\(actorName) 使用上忍查看了 \(targetName) 後選擇放過",
            isHighlight: false
        )
    }

    // MARK: - Round Logs

    /// 新輪次開始分隔線
    static func roundStarted(round: Int) -> GameLogEntry {
        GameLogEntry(
            type: .phaseStarted,
            actorId: "system",
            actorName: "系統",
            publicMessage: "════════ 第 \(round) 輪 開始 ════════",
            isHighlight: true
        )
    }
}

// MARK: - Debug Helpers

#if DEBUG
nonisolated extension GameLogEntry {
    static func mock(
        type: GameLogType = .cardPlayed,
        message: String = "測試 Log"
    ) -> GameLogEntry {
        GameLogEntry(
            type: type,
            actorId: "mock_player",
            actorName: "測試玩家",
            message: message
        )
    }

    static func mockLogs() -> [GameLogEntry] {
        [
            .phaseStarted(phase: "密探階段"),
            .cardPlayed(actorId: "p1", actorName: "志明", card: NinjaCard.mock(type: .spy, number: 4)),
            .cardPlayed(actorId: "p2", actorName: "小玉", card: NinjaCard.mock(type: .spy, number: 2)),
            .cardSkipped(actorId: "p3", actorName: "阿花", phaseName: "密探階段"),
            .factionViewed(actorId: "p2", actorName: "小玉", targetId: "p1", targetName: "志明", card: NinjaCard.mock(type: .spy, number: 2)),
            .factionViewed(actorId: "p1", actorName: "志明", targetId: "p3", targetName: "阿花", card: NinjaCard.mock(type: .spy, number: 4)),
            .phaseStarted(phase: "隱士階段")
        ]
    }
}
#endif
