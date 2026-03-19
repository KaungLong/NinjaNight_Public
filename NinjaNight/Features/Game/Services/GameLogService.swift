//
//  GameLogService.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/30.
//

import Foundation
import Combine

// MARK: - GameLogService

/// 遊戲日誌服務
/// 管理遊戲日誌的新增、查詢和通知
@MainActor
final class GameLogService: ObservableObject, GameLogWriting {
    
    // MARK: - Published Properties
    
    /// 所有日誌條目（時間順序）
    @Published private(set) var logs: [GameLogEntry] = []
    
    /// 最新的高亮日誌（用於即時公告）
    @Published private(set) var latestHighlight: GameLogEntry?
    
    /// 是否正在顯示公告
    @Published var isShowingAnnouncement: Bool = false
    
    // MARK: - Private Properties
    
    private var announcementTask: Task<Void, Never>?
    private var announcementQueue: [GameLogEntry] = []
    private var seenLogIds: Set<UUID> = []
    private var recentPhaseLogKeys: [String: Date] = [:]
    private var announcementDuration: TimeInterval { AppConfigStore.shared.logAnnouncementDuration }
    private var phaseLogDedupeWindow: TimeInterval { AppConfigStore.shared.logPhaseDedupeWindow }
    
    // MARK: - Public Methods
    
    /// 新增日誌條目
    func append(_ entry: GameLogEntry) {
        // Firebase reconnect / observer 重建時，可能重播同一筆 childAdded
        guard !seenLogIds.contains(entry.id) else {
            Logger.game("📜 Skip duplicated log id: \(entry.id)")
            return
        }
        seenLogIds.insert(entry.id)
        
        // 避免同階段文案在短時間重複刷屏（同 round + type + message）
        if shouldSkipPhaseDuplicate(entry) {
            return
        }
        
        logs.append(entry)
        Logger.game("📜 Log: \(entry.type.icon) \(entry.message)")
        
        // 如果是高亮條目且有公開訊息，顯示即時公告
        // 避免 private-only log（publicMessage 為空）覆蓋真正公告
        if entry.isHighlight, !entry.publicMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            showAnnouncement(entry)
        }
    }
    
    /// 批次新增日誌條目
    func append(contentsOf entries: [GameLogEntry]) {
        for entry in entries {
            append(entry)
        }
    }
    
    /// 清空日誌
    func clear() {
        logs.removeAll()
        latestHighlight = nil
        isShowingAnnouncement = false
        announcementTask?.cancel()
        announcementQueue.removeAll()
        seenLogIds.removeAll()
        recentPhaseLogKeys.removeAll()
    }
    
    /// 取得指定類型的日誌（可選過濾輪次）
    func logs(of type: GameLogType, round: Int? = nil) -> [GameLogEntry] {
        logs.filter { 
            $0.type == type && (round == nil || $0.round == round)
        }
    }
    
    /// 取得指定玩家的日誌（可選過濾輪次）
    func logs(forPlayer playerId: String, round: Int? = nil) -> [GameLogEntry] {
        logs.filter { 
            ($0.actorId == playerId || $0.targetIds?.contains(playerId) == true) &&
            (round == nil || $0.round == round)
        }
    }
    
    /// 取得指定輪次的日誌
    func logs(forRound round: Int) -> [GameLogEntry] {
        logs.filter { $0.round == round }
    }
    
    // MARK: - Private Methods
    
    private func showAnnouncement(_ entry: GameLogEntry) {
        if isShowingAnnouncement {
            announcementQueue.append(entry)
            return
        }
        startAnnouncement(entry)
    }
    
    private func startAnnouncement(_ entry: GameLogEntry) {
        latestHighlight = entry
        isShowingAnnouncement = true
        
        announcementTask?.cancel()
        announcementTask = Task {
            try? await Task.sleep(for: .seconds(announcementDuration))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if self.announcementQueue.isEmpty {
                    self.isShowingAnnouncement = false
                    self.latestHighlight = nil
                } else {
                    let next = self.announcementQueue.removeFirst()
                    self.startAnnouncement(next)
                }
            }
        }
    }
    
    /// 手動關閉公告
    func dismissAnnouncement() {
        announcementTask?.cancel()
        if announcementQueue.isEmpty {
            isShowingAnnouncement = false
            latestHighlight = nil
        } else {
            let next = announcementQueue.removeFirst()
            startAnnouncement(next)
        }
    }
    
    private func shouldSkipPhaseDuplicate(_ entry: GameLogEntry) -> Bool {
        guard entry.type == .phaseStarted || entry.type == .phaseEnded else {
            return false
        }
        
        let now = Date()
        let key = "\(entry.round)|\(entry.type.rawValue)|\(entry.publicMessage)"
        
        // 僅去除短時間內重複文案，保留跨輪次與正常流程訊息
        if let previous = recentPhaseLogKeys[key],
           now.timeIntervalSince(previous) < phaseLogDedupeWindow {
            Logger.game("📜 Skip duplicated phase log: \(entry.publicMessage)")
            return true
        }
        
        recentPhaseLogKeys[key] = now
        recentPhaseLogKeys = recentPhaseLogKeys.filter {
            now.timeIntervalSince($0.value) < (phaseLogDedupeWindow * 4)
        }
        return false
    }
}

// MARK: - Convenience Log Methods

extension GameLogService {
    
    /// 記錄階段開始
    func logPhaseStarted(_ phaseName: String) {
        append(.phaseStarted(phase: phaseName))
    }
    
    /// 記錄出牌
    func logCardPlayed(actorId: String, actorName: String, card: NinjaCard) {
        append(.cardPlayed(actorId: actorId, actorName: actorName, card: card))
    }
    
    /// 記錄跳過
    func logCardSkipped(actorId: String, actorName: String, phaseName: String) {
        append(.cardSkipped(actorId: actorId, actorName: actorName, phaseName: phaseName))
    }
    
    /// 記錄玩家確認流派
    func logFactionConfirmed(playerId: String, playerName: String) {
        append(.factionConfirmed(playerId: playerId, playerName: playerName))
    }
    
    /// 記錄階段結束
    func logPhaseEnded(_ phaseName: String) {
        append(.phaseEnded(phase: phaseName))
    }
    
    /// 記錄輪抽保留卡牌
    func logDraftKept(playerId: String, playerName: String, cardName: String, round: Int) {
        append(.draftKept(playerId: playerId, playerName: playerName, cardName: cardName, round: round))
    }
    
    /// 記錄傳牌完成
    func logDraftPassed(playerId: String, playerName: String, targetName: String, cardCount: Int, round: Int) {
        append(.draftPassed(playerId: playerId, playerName: playerName, targetName: targetName, cardCount: cardCount, round: round))
    }
    
    /// 記錄收到上家傳牌
    func logDraftReceived(playerId: String, playerName: String, sourceName: String, cardCount: Int) {
        append(.draftReceived(playerId: playerId, playerName: playerName, sourceName: sourceName, cardCount: cardCount))
    }
    
    /// 記錄查看流派牌
    func logFactionViewed(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        card: NinjaCard
    ) {
        append(.factionViewed(
            actorId: actorId,
            actorName: actorName,
            targetId: targetId,
            targetName: targetName,
            card: card
        ))
    }
    
    /// 記錄發動攻擊
    func logAttackLaunched(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        card: NinjaCard
    ) {
        append(.attackLaunched(
            actorId: actorId,
            actorName: actorName,
            targetId: targetId,
            targetName: targetName,
            card: card
        ))
    }
    
    /// 記錄公開流派牌
    func logFactionRevealed(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        faction: Faction
    ) {
        append(.factionRevealed(
            actorId: actorId,
            actorName: actorName,
            targetId: targetId,
            targetName: targetName,
            faction: faction
        ))
    }
    
    /// 記錄玩家被殺
    func logPlayerKilled(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String
    ) {
        append(.playerKilled(
            actorId: actorId,
            actorName: actorName,
            targetId: targetId,
            targetName: targetName
        ))
    }
    
    /// 記錄反制牌使用（含殉道者/還施僧類型）
    func logCounterCardUsed(
        actorId: String,
        actorName: String,
        attackerId: String,
        attackerName: String,
        counterType: CounterType
    ) {
        append(.counterCardUsed(
            actorId: actorId,
            actorName: actorName,
            attackerId: attackerId,
            attackerName: attackerName,
            counterType: counterType
        ))
    }
    
    /// 記錄效果開始執行（即時日誌）
    func logEffectExecuting(
        actorId: String,
        actorName: String,
        targetId: String,
        targetName: String,
        card: NinjaCard
    ) {
        append(.effectExecuting(
            actorId: actorId,
            actorName: actorName,
            targetId: targetId,
            targetName: targetName,
            card: card
        ))
    }
}
