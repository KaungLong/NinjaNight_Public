//
//  PlayerPresence.swift
//  NinjaNight
//
//  Created by Codex on 2026/2/17.
//

import Foundation

/// 遊戲內玩家連線 Presence（來自 Realtime Database）
nonisolated struct PlayerPresence: Sendable, Equatable {
    let isConnected: Bool
    let lastSeen: Date

    var lastSeenTimestamp: TimeInterval {
        lastSeen.timeIntervalSince1970
    }
}
