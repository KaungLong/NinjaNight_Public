//
//  GameTableSection.swift
//  NinjaNight
//
//  行動階段 - 遊戲桌區域
//  解耦版：使用參數注入取代 GameViewModel 依賴
//

import SwiftUI

// MARK: - GameTableSection

/// 行動階段的遊戲桌區域
/// 負責顯示所有玩家的座位、手牌數量、狀態標記等
struct GameTableSection: View {
    let players: [Player]
    let currentPlayerId: String
    let playerHandCounts: [String: Int]
    let currentActorId: String?
    let targetedPlayerId: String?
    let revealedFactionPlayerIds: Set<String>
    let playerHonorTokens: [String: Int]
    let shapeshifterTargetedPlayerIds: Set<String>
    
    var body: some View {
        GameTableView(
            players: players,
            currentPlayerId: currentPlayerId,
            playerHandCounts: playerHandCounts,
            showFactions: false,
            currentActorId: currentActorId,
            targetedPlayerId: targetedPlayerId,
            revealedFactionPlayerIds: revealedFactionPlayerIds,
            playerHonorTokens: playerHonorTokens,
            shapeshifterTargetedPlayerIds: shapeshifterTargetedPlayerIds
        )
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        Text("GameTableSection Preview")
            .foregroundColor(.white)
    }
}
#endif
