//
//  GameViewModel+ViewComputedProperties.swift
//  NinjaNight
//
//  GameViewModel 的 View 導向計算屬性（唯讀，供 SwiftUI View 綁定）
//

import SwiftUI

extension GameViewModel {

    // MARK: - Player

    /// 當前玩家
    var currentPlayer: Player? {
        players.first { $0.id == playerId }
    }

    /// 等待中的玩家名稱列表
    var waitingPlayerNames: [String] {
        progress.waiting.compactMap { id in
            players.first { $0.id == id }?.displayName
        }
    }

    // MARK: - Participation

    /// 是否需要我行動（在等待列表中）
    var needsMyAction: Bool {
        guard !isObserverOnlyForCurrentRound else { return false }
        return progress.required.contains(playerId) && !progress.completed.contains(playerId)
    }

    /// 當前玩家是否為觀戰/隔離（不可提交）
    var isObserverOnlyForCurrentRound: Bool {
        let mode = participationMode(for: playerId)
        return RoundParticipationPolicy.isObserverOnly(mode: mode, isMockPlayerId: playerId.hasPrefix("mock_"))
    }

    var canCurrentPlayerSubmit: Bool {
        canLocalPlayerSubmit()
    }

    var participationStatusBannerText: String? {
        guard isObserverOnlyForCurrentRound else { return nil }
        return RoundParticipationPolicy.statusBannerText(for: participationMode(for: playerId))
    }

    // MARK: - Connection Banner

    /// 是否顯示連線提示橫幅
    var shouldShowConnectionBanner: Bool {
        ConnectionBannerPresenter.shouldShow(state: connectionState)
    }

    var connectionBannerText: String {
        ConnectionBannerPresenter.text(state: connectionState, queuedCount: queuedSubmissionCount)
    }

    var connectionBannerIcon: String {
        ConnectionBannerPresenter.icon(state: connectionState)
    }

    var connectionBannerColor: Color {
        ConnectionBannerPresenter.color(state: connectionState)
    }

    var shouldShowDisconnectedTakeoverAlert: Bool {
        isHost && disconnectedTakeoverAlert != nil
    }

    // MARK: - Action Phase

    /// 執行階段統一路由狀態（委託給 ExecutionPhaseCalculator）
    var executionPhaseState: ExecutionPhaseState {
        ExecutionPhaseCalculator.calculate(
            ExecutionPhaseCalculator.Context(
                localPlayerId: currentPlayer?.id,
                pendingInteraction: pendingInteraction,
                revealedInfo: revealedInfo,
                currentExecution: currentExecution,
                hasSubmittedTarget: hasSubmittedTarget,
                needsMyAction: needsMyAction,
                isRevealConfirmationReady: isRevealConfirmationReady,
                players: players
            )
        )
    }

    /// 行動階段標題
    var phaseTitle: String {
        switch phase {
        case .drafting:
            return round > 1 ? "輪抽階段 - 第 \(round) 輪" : "輪抽階段"
        case .action:
            if let subPhase = subPhase {
                let stepText = step == .cardSelection ? "選牌" : "執行"
                return "\(subPhase.emoji) \(subPhase.displayName) - \(stepText)"
            }
            return "行動階段"
        default:
            return phase.displayName
        }
    }

    // MARK: - Honor Tokens

    /// 預計獲得榮譽標記的玩家 ID 集合（用於揭示階段顯示獎杯）
    ///
    /// 優先使用 roundResult.tokenRecipients（Firebase 權威結果）；
    /// 僅在 roundResult 不可用時才用本地陣營計算（reveal 階段預覽，可能不準確）。
    var expectedTokenRecipientIds: Set<String> {
        if let result = roundResult {
            return Set(result.tokenRecipients)
        }

        let lotusAlive = players.filter { $0.isAlive && $0.factionCard?.faction == .lotus }.map(\.id)
        let craneAlive = players.filter { $0.isAlive && $0.factionCard?.faction == .crane }.map(\.id)
        let roninAlive = players.filter { $0.isAlive && $0.factionCard?.faction == .ronin }.map(\.id)

        let winningFaction: Faction? = lotusAlive.count > craneAlive.count ? .lotus
            : craneAlive.count > lotusAlive.count ? .crane
            : nil

        if let faction = winningFaction {
            let allFactionMembers = players.filter { $0.factionCard?.faction == faction }.map(\.id)
            return Set(allFactionMembers + roninAlive)
        } else {
            return Set(lotusAlive + craneAlive + roninAlive)
        }
    }
}
