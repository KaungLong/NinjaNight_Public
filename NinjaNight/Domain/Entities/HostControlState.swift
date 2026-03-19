//
//  HostControlState.swift
//  NinjaNight
//
//  Host 接班控制狀態（Realtime Database）
//

import Foundation

/// 遊戲內主控 Host 狀態（以 RTDB 為準）
nonisolated struct HostControlState: Sendable, Equatable {
    let activeHostId: String
    let hostEpoch: Int
    let updatedAt: Date
}
