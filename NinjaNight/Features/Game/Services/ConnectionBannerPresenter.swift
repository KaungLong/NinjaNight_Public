//
//  ConnectionBannerPresenter.swift
//  NinjaNight
//

import SwiftUI

// MARK: - ConnectionBannerPresenter

/// 純靜態展示邏輯：將 GameConnectionState 轉為連線橫幅所需的文字、圖示與顏色
/// 零副作用，完全可單元測試
enum ConnectionBannerPresenter {

    nonisolated static func shouldShow(state: GameConnectionState) -> Bool {
        switch state {
        case .disconnected, .reconnecting:
            return true
        case .unknown, .connected:
            return false
        }
    }

    nonisolated static func text(state: GameConnectionState, queuedCount: Int) -> String {
        switch state {
        case .disconnected:
            return queuedCount > 0
                ? "網路中斷，已排隊 \(queuedCount) 筆操作，等待重連..."
                : "網路中斷，正在等待重連..."
        case .reconnecting:
            return queuedCount > 0
                ? "網路已恢復，正在同步並送出 \(queuedCount) 筆排隊操作..."
                : "網路已恢復，正在同步遊戲狀態..."
        case .connected:
            return "連線正常"
        case .unknown:
            return ""
        }
    }

    nonisolated static func icon(state: GameConnectionState) -> String {
        switch state {
        case .disconnected:  return "wifi.slash"
        case .reconnecting:  return "arrow.triangle.2.circlepath"
        case .connected:     return "wifi"
        case .unknown:       return "questionmark.circle"
        }
    }

    nonisolated static func color(state: GameConnectionState) -> Color {
        switch state {
        case .disconnected:  return Color.red.opacity(0.9)
        case .reconnecting:  return Color.orange.opacity(0.9)
        case .connected:     return Color.green.opacity(0.9)
        case .unknown:       return Color.gray.opacity(0.9)
        }
    }
}
