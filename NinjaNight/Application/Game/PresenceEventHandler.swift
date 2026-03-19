//
//  PresenceEventHandler.swift
//  NinjaNight
//

import Foundation

// MARK: - PresenceContext

struct PresenceContext {
    let isHost: Bool
    let localPlayerId: String
    let players: [Player]
    let activeHostId: String?
    let roundParticipationStates: [String: RoundParticipationState]
    let temporarilyMockControlledPlayerIds: Set<String>
    let dismissedTakeoverPromptPlayerIds: Set<String>
    let automatedPlayerIds: Set<String>
    let disconnectedTakeoverAlertPlayerId: String?
}

// MARK: - TakeoverEvaluation

struct TakeoverEvaluation {
    /// 要顯示接管彈窗的玩家（nil 表示不顯示）
    var showAlert: (playerId: String, displayName: String)? = nil
    /// 應清除目前彈窗
    var clearCurrentAlert: Bool = false
    /// 重新連線後需從 dismissedSet 移除的玩家 ID
    var reconnectedPlayers: Set<String> = []
    /// 隔離中重連、改為觀戰的玩家 ID
    var isolatedPlayersToSpectating: [String] = []
}

// MARK: - HostFailoverEvaluation

struct HostFailoverEvaluation {
    let oldHostId: String
    let newHostId: String
}

// MARK: - PresenceEventHandler

final class PresenceEventHandler {
    /// Presence 連線狀態快照（供斷線/重連日誌差異比對）
    private var lastPresenceConnectivity: [String: Bool] = [:]

    /// Host 接班節流（避免重複搶主）
    private(set) var lastHostFailoverAttemptAt: Date?

    // MARK: Connectivity Logs

    /// 純評估：與上次快照比對，產生需要寫入的連線日誌條目
    func evaluateConnectivityLogs(
        presences: [String: PlayerPresence],
        context: PresenceContext
    ) -> [GameLogEntry] {
        let currentMap = presences.mapValues(\.isConnected)
        defer { lastPresenceConnectivity = currentMap }

        // 非 Host 只更新快照，不產生日誌
        guard context.isHost else { return [] }

        // 第一筆資料只做 baseline，不回補歷史事件
        guard !lastPresenceConnectivity.isEmpty else { return [] }

        var entries: [GameLogEntry] = []
        for player in context.players {
            if player.id == context.localPlayerId { continue }
            if player.id.hasPrefix("mock_") { continue }

            guard let newValue = currentMap[player.id],
                  let oldValue = lastPresenceConnectivity[player.id],
                  oldValue != newValue else {
                continue
            }

            entries.append(
                .playerConnectionChanged(
                    playerId: player.id,
                    playerName: player.displayName,
                    isConnected: newValue
                )
            )
        }
        return entries
    }

    // MARK: Host Failover

    /// 純評估：判斷是否需要進行 Host 接班，回傳接班資訊（含冷卻判斷）
    func evaluateHostFailover(
        presences: [String: PlayerPresence],
        context: PresenceContext
    ) -> HostFailoverEvaluation? {
        guard !context.localPlayerId.hasPrefix("mock_") else { return nil }

        let currentHostId = context.activeHostId ?? context.players.first(where: { $0.isHost })?.id
        guard let currentHostId else { return nil }
        guard currentHostId != context.localPlayerId else { return nil }

        guard let hostPresence = presences[currentHostId],
              hostPresence.isConnected == false else {
            return nil
        }

        let now = Date()
        let offlineSeconds = now.timeIntervalSince(hostPresence.lastSeen)
        let failoverThreshold = AppConfigStore.shared.hostFailoverThresholdSeconds
        guard offlineSeconds >= failoverThreshold else { return nil }

        let cooldown = AppConfigStore.shared.hostElectionCooldownSeconds
        if let lastAttempt = lastHostFailoverAttemptAt,
           now.timeIntervalSince(lastAttempt) < cooldown {
            return nil
        }

        let eligibleCandidates = context.players
            .filter { !$0.id.hasPrefix("mock_") }
            .filter { presences[$0.id]?.isConnected == true }
            .map(\.id)
            .sorted()

        guard let electedHostId = eligibleCandidates.first,
              electedHostId == context.localPlayerId else {
            return nil
        }

        return HostFailoverEvaluation(oldHostId: currentHostId, newHostId: context.localPlayerId)
    }

    /// VM 在發起 attemptHostFailover 前呼叫，記錄嘗試時間
    func markFailoverAttempt() {
        lastHostFailoverAttemptAt = Date()
    }

    // MARK: Disconnected Takeover

    /// 純評估：判斷哪些玩家需要接管提示，回傳決策（VM 負責執行副作用）
    func evaluateTakeoverCandidates(
        presences: [String: PlayerPresence],
        context: PresenceContext
    ) -> TakeoverEvaluation {
        guard context.isHost else { return TakeoverEvaluation() }

        let takeoverThreshold = AppConfigStore.shared.takeoverPromptThresholdSeconds
        let now = Date()

        var result = TakeoverEvaluation()

        // 重新連線的玩家：從 dismissedSet 移除
        for (playerId, presence) in presences where presence.isConnected {
            if context.dismissedTakeoverPromptPlayerIds.contains(playerId) {
                result.reconnectedPlayers.insert(playerId)
            }
        }

        // 隔離中重連的玩家：切換為觀戰
        for (playerId, presence) in presences where presence.isConnected {
            if let state = context.roundParticipationStates[playerId],
               state.mode == .isolatedThisRound {
                result.isolatedPlayersToSpectating.append(playerId)
            }
        }

        // 候選接管玩家篩選
        let candidates = context.players.filter { player in
            if player.id == context.localPlayerId { return false }
            if player.id.hasPrefix("mock_") { return false }
            if !player.isAlive { return false }
            let mode = context.roundParticipationStates[player.id]?.mode ?? .active
            if mode != .active { return false }
            if context.temporarilyMockControlledPlayerIds.contains(player.id) { return false }
            if context.automatedPlayerIds.contains(player.id) { return false }
            guard let presence = presences[player.id] else { return false }
            if presence.isConnected { return false }
            let offlineSeconds = now.timeIntervalSince(presence.lastSeen)
            return offlineSeconds >= takeoverThreshold
        }

        guard let next = candidates.first(where: { !context.dismissedTakeoverPromptPlayerIds.contains($0.id) }) else {
            // 若目前彈窗對象已重連，則清除彈窗
            if let currentAlertId = context.disconnectedTakeoverAlertPlayerId,
               presences[currentAlertId]?.isConnected == true {
                result.clearCurrentAlert = true
            }
            return result
        }

        if context.disconnectedTakeoverAlertPlayerId != next.id {
            result.showAlert = (playerId: next.id, displayName: next.displayName)
        }

        return result
    }

    // MARK: Reset

    func reset() {
        lastPresenceConnectivity.removeAll()
        lastHostFailoverAttemptAt = nil
    }
}
