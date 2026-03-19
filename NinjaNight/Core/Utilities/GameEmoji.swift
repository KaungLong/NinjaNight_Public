//
//  GameEmoji.swift
//  NinjaNight
//
//  遊戲內 Emoji 單一來源，避免各處硬編碼不一致
//

import Foundation

nonisolated enum GameEmoji {
    // MARK: - Core

    static let honorToken = "🏵"
    static let trophy = "🏆"
    static let tie = "⚖️"
    static let swords = "⚔️"
    static let ninja = "🥷"
    static let skull = "💀"
    static let unknown = "❓"

    // MARK: - Faction

    nonisolated enum Faction {
        static let lotus = "🪷"
        static let crane = "🦢"
        static let ronin = GameEmoji.swords
    }
}
