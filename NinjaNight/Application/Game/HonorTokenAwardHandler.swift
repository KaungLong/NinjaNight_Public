//
//  HonorTokenAwardHandler.swift
//  NinjaNight
//

import Foundation

// MARK: - HonorTokenAwardHandler

/// 負責榮譽標記彈窗去重與事件產生（殉道者 / 揭示回合勝者）
final class HonorTokenAwardHandler {
    /// Reveal 階段彈窗去重（key: round-playerId-tokenId）
    private var shownRevealTokenAwardKeys: Set<String> = []

    // MARK: Martyr

    /// 殉道者獲得榮譽標記通知；若本地玩家是目標則回傳事件，否則回傳 nil
    func handleMartyrTokenAward(_ state: SyncGameState, localPlayerId: String) -> HonorTokenAwardEvent? {
        guard let martyrAward = state.martyrTokenAward,
              martyrAward.playerId == localPlayerId else { return nil }

        Logger.gameImportant("🙏 [Martyr] Showing honor token overlay: +\(martyrAward.token.value.rawValue) points")
        return HonorTokenAwardEvent(
            playerId: martyrAward.playerId,
            playerName: martyrAward.playerName,
            reason: .martyrCounter,
            token: martyrAward.token
        )
    }

    // MARK: Drawn Tokens (Reveal Round Winner)

    struct DrawnTokensResult {
        var drawnTokens: [String: HonorToken]?
        var awardEvent: HonorTokenAwardEvent?
    }

    /// 更新本輪抽取標記，若本地玩家是回合勝者則同時回傳彈窗事件
    func handleDrawnTokens(
        _ state: SyncGameState,
        localPlayerId: String,
        localPlayerName: String
    ) -> DrawnTokensResult {
        guard let drawnTokens = state.drawnTokens, !drawnTokens.isEmpty else {
            return DrawnTokensResult()
        }

        var result = DrawnTokensResult(drawnTokens: drawnTokens)

        guard state.phase == .reveal,
              let myToken = drawnTokens[localPlayerId] else {
            return result
        }

        result.awardEvent = queueRevealRoundWinnerTokenOverlayIfNeeded(
            token: myToken,
            round: state.round,
            localPlayerId: localPlayerId,
            localPlayerName: localPlayerName
        )
        return result
    }

    // MARK: Private

    private func queueRevealRoundWinnerTokenOverlayIfNeeded(
        token: HonorToken,
        round: Int,
        localPlayerId: String,
        localPlayerName: String
    ) -> HonorTokenAwardEvent? {
        let dedupeKey = "\(round)-\(localPlayerId)-\(token.id.uuidString)"
        guard !shownRevealTokenAwardKeys.contains(dedupeKey) else { return nil }
        shownRevealTokenAwardKeys.insert(dedupeKey)

        Logger.gameImportant("\(GameEmoji.honorToken) [Reveal] Showing round winner token overlay: +\(token.value.rawValue)")
        return HonorTokenAwardEvent(
            id: dedupeKey,
            playerId: localPlayerId,
            playerName: localPlayerName,
            reason: .roundWinner,
            token: token
        )
    }

    // MARK: Reset

    func reset() {
        shownRevealTokenAwardKeys.removeAll()
    }
}
