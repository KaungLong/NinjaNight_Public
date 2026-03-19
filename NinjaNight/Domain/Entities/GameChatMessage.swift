//
//  GameChatMessage.swift
//  NinjaNight
//
//  遊戲內聊天室訊息模型
//

import Foundation

nonisolated struct GameChatMessage: Identifiable, Equatable, Sendable {
    let id: String
    let senderId: String
    let senderName: String
    let content: String
    let timestampMs: Int64

    var sentAt: Date {
        Date(timeIntervalSince1970: Double(timestampMs) / 1000)
    }
}
