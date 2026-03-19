//
//  GameSummaryLogger.swift
//  NinjaNight
//

import Foundation

/// 負責摘要日誌的去重寫入（Reveal / Scoring / Finished 三個階段）
final class GameSummaryLogger {
    private var lastRevealSummaryLoggedRound: Int?
    private var lastScoringSummaryLoggedRound: Int?
    private var lastFinishedSummaryKey: String?

    func appendRevealSummaryIfNeeded(state: SyncGameState, players: [Player], to logService: any GameLogWriting) {
        guard state.phase == .reveal,
              lastRevealSummaryLoggedRound != state.round else {
            return
        }
        lastRevealSummaryLoggedRound = state.round

        guard let result = state.roundResult else { return }

        let winnerText = result.winnerDisplayTextWithMastermind

        let mastermindText: String
        if let holderId = result.mastermindHolder,
           let holderName = players.first(where: { $0.id == holderId })?.displayName {
            mastermindText = holderName
        } else {
            mastermindText = "無"
        }

        let summary = "第 \(state.round) 回合揭示摘要｜勝方：\(winnerText)｜首腦：\(mastermindText)｜榮譽標記：\(result.tokenRecipients.count) 人"

        let entry = GameLogEntry(
            type: .phaseStarted,
            actorId: "system",
            actorName: "系統",
            publicMessage: summary,
            isHighlight: false,
            round: state.round
        )
        logService.append(entry)
    }

    func appendScoringSummaryIfNeeded(state: SyncGameState, players: [Player], to logService: any GameLogWriting) {
        guard state.phase == .scoring,
              lastScoringSummaryLoggedRound != state.round else {
            return
        }
        lastScoringSummaryLoggedRound = state.round

        guard let result = state.roundResult else { return }

        let winnerText = result.winnerDisplayTextWithMastermind

        let mastermindText: String
        if let holderId = result.mastermindHolder,
           let holderName = players.first(where: { $0.id == holderId })?.displayName {
            mastermindText = holderName
        } else {
            mastermindText = "無"
        }

        let summary = "第 \(state.round) 回合結算摘要｜勝方：\(winnerText)｜首腦：\(mastermindText)｜榮譽標記：\(result.tokenRecipients.count) 人"

        let entry = GameLogEntry(
            type: .phaseStarted,
            actorId: "system",
            actorName: "系統",
            publicMessage: summary,
            isHighlight: false,
            round: state.round
        )
        logService.append(entry)
    }

    func appendFinishedSummaryIfNeeded(state: SyncGameState, players: [Player], currentRound: Int, to logService: any GameLogWriting) {
        guard state.phase == .finished else { return }

        let winnerIds = (state.finalWinners ?? []).sorted()
        let settledRound = state.round > 0 ? state.round : currentRound
        let key = "\(settledRound)|\(winnerIds.joined(separator: ","))"
        guard lastFinishedSummaryKey != key else { return }
        lastFinishedSummaryKey = key

        let winnerText: String
        if winnerIds.isEmpty {
            winnerText = "勝利者資料同步中"
        } else {
            winnerText = winnerIds.map { id in
                let name = players.first(where: { $0.id == id })?.displayName ?? id
                let score = players.first(where: { $0.id == id })?.honorPoints ?? 0
                return "\(name)(\(score)分)"
            }.joined(separator: "、")
        }

        let summary = "遊戲結束｜勝利者：\(winnerText)｜回合：第 \(max(settledRound, 1)) 回合"
        logService.append(.gameFinished(summary: summary, round: max(settledRound, 1)))
    }

    func reset() {
        lastRevealSummaryLoggedRound = nil
        lastScoringSummaryLoggedRound = nil
        lastFinishedSummaryKey = nil
    }
}
