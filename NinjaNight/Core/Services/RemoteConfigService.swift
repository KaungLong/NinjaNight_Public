//
//  RemoteConfigService.swift
//  NinjaNight
//
//  App 端遠端設定載入、版本比對與本地快取
//

import Foundation

// MARK: - AppConfig Schema

struct AppConfigSnapshot: Codable, Sendable {
    struct TricksterEffectContent: Codable, Sendable {
        let description: String
        let shortDescription: String
    }

    let version: Int
    let cardDescriptions: [String: String]
    let tricksterEffects: [String: TricksterEffectContent]
    let gameParameters: [String: Double]
    let uiStrings: [String: String]

    init(
        version: Int,
        cardDescriptions: [String: String],
        tricksterEffects: [String: TricksterEffectContent],
        gameParameters: [String: Double],
        uiStrings: [String: String]
    ) {
        self.version = version
        self.cardDescriptions = cardDescriptions
        self.tricksterEffects = tricksterEffects
        self.gameParameters = gameParameters
        self.uiStrings = uiStrings
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        cardDescriptions = try container.decodeIfPresent([String: String].self, forKey: .cardDescriptions) ?? [:]
        tricksterEffects = try container.decodeIfPresent([String: TricksterEffectContent].self, forKey: .tricksterEffects) ?? [:]
        gameParameters = try container.decodeIfPresent([String: Double].self, forKey: .gameParameters) ?? [:]
        uiStrings = try container.decodeIfPresent([String: String].self, forKey: .uiStrings) ?? [:]
    }

    func merged(with fallback: AppConfigSnapshot) -> AppConfigSnapshot {
        var mergedCards = fallback.cardDescriptions
        mergedCards.merge(cardDescriptions) { _, new in new }

        var mergedTrickster = fallback.tricksterEffects
        mergedTrickster.merge(tricksterEffects) { _, new in new }

        var mergedParameters = fallback.gameParameters
        mergedParameters.merge(gameParameters) { _, new in new }

        var mergedUI = fallback.uiStrings
        mergedUI.merge(uiStrings) { _, new in new }

        return AppConfigSnapshot(
            version: max(version, fallback.version),
            cardDescriptions: mergedCards,
            tricksterEffects: mergedTrickster,
            gameParameters: mergedParameters,
            uiStrings: mergedUI
        )
    }

    static var bundledDefault: AppConfigSnapshot {
        var tricksterEffects: [String: TricksterEffectContent] = [:]
        for effect in TricksterEffect.allCases {
            let key = String(effect.rawValue)
            tricksterEffects[key] = TricksterEffectContent(
                description: TricksterEffect.defaultDescriptionsByRawValue[key] ?? "",
                shortDescription: TricksterEffect.defaultShortDescriptionsByRawValue[key] ?? ""
            )
        }

        return AppConfigSnapshot(
            version: 1,
            cardDescriptions: NinjaCardType.defaultEffectDescriptionsByRawValue,
            tricksterEffects: tricksterEffects,
            gameParameters: [
                "timing.roundIntroCountdown": 7,
                "timing.readyCountdown": Double(Constants.Timing.readyCountdown),
                "timing.draftTime": Double(Constants.Timing.draftTime),
                "timing.actionTime": Double(Constants.Timing.actionTime),
                "timing.phaseTransitionDelay": Constants.Timing.phaseTransitionDelay,
                "timing.resultDisplayTime": Constants.Timing.resultDisplayTime,
                "timing.autoSkipDelay": Constants.Timing.autoSkipDelay,
                "timing.actionResultDisplayTime": Constants.Timing.actionResultDisplayTime,
                "timing.subPhaseTransitionTime": Constants.Timing.subPhaseTransitionTime,
                "timing.victoryCheckCountdown": 5,
                "timing.phaseAutoAdvanceDelay": 0.5,
                "animation.cardFlipDuration": Constants.Animation.cardFlipDuration,
                "animation.cardMoveDuration": Constants.Animation.cardMoveDuration,
                "animation.fadeDuration": Constants.Animation.fadeDuration,
                "animation.springResponse": Constants.Animation.springResponse,
                "animation.springDamping": Constants.Animation.springDamping,
                "animation.factionReveal.shuffleDuration": 1.8,
                "animation.factionReveal.deckSettleDuration": 0.5,
                "animation.factionReveal.drawToCenterDelay": 0.35,
                "animation.factionReveal.drawnHoldDuration": 0.6,
                "animation.factionReveal.flipDuration": 0.5,
                "animation.factionReveal.postRevealDelay": 0.4,
                "animation.reveal.mastermindSpotlightPulseDuration": 0.75,
                "animation.reveal.mastermindSpotlightPulseRepeatCount": 4,
                "animation.reveal.mastermindSpotlightHoldDuration": 3.0,
                "animation.reveal.mastermindSpotlightFadeOutDuration": 0.35,
                "animation.scoring.honorRowPulseDuration": 0.95,
                "animation.scoring.tokenProgressSpringResponse": 0.5,
                "animation.finished.trophyPulseDuration": 1.1,
                "animation.finished.headerRevealSpringResponse": 0.5,
                "animation.finished.winnersRevealDelay": 0.18,
                "animation.finished.winnersRevealSpringResponse": 0.52,
                "animation.finished.rankingRevealDelay": 0.16,
                "animation.finished.rankingRevealDuration": 0.28,
                "animation.finished.rankingRevealDurationReducedMotion": 0.18,
                "log.announcementDuration": 5.0,
                "log.phaseLogDedupeWindow": 2.0,
                "network.heartbeatInterval": 10.0,
                "network.takeoverPromptThresholdSeconds": 15.0,
                "network.hostFailoverThresholdSeconds": 22.0,
                "network.hostElectionCooldownSeconds": 12.0,
                "network.reconnectWatchdogThresholdSeconds": 18.0,
                "network.reconnectWatchdogCooldownSeconds": 30.0,
                "network.isolationRoundsAfterTakeover": 1.0,
                "network.outboxFlushRetryBaseSeconds": 1.2,
                "network.outboxFlushRetryMaxSeconds": 12.0,
                "network.submissionWriteTimeoutSeconds": 4.5,
                "network.logBackfillLimit": 120.0,
                "feature.waitingRoomTestControlsEnabled": 1.0
            ],
            uiStrings: [
                "phase.action.spy.description": "查看目標玩家的流派牌",
                "phase.action.hermit.description": "查看目標玩家的流派牌與一張忍者牌",
                "phase.action.trickster.description": "發動騙徒牌對應效果",
                "phase.action.blindAssassin.description": "攻擊一名玩家",
                "phase.action.jonin.description": "查看目標後可選擇擊殺"
            ]
        )
    }
}

// MARK: - AppConfigStore

final class AppConfigStore: @unchecked Sendable {
    static let shared = AppConfigStore()

    private let lock = NSLock()
    private var snapshot: AppConfigSnapshot = .bundledDefault

    private init() {}

    func replace(with newSnapshot: AppConfigSnapshot) {
        lock.lock()
        snapshot = newSnapshot
        lock.unlock()
    }

    var currentVersion: Int {
        lock.lock()
        let value = snapshot.version
        lock.unlock()
        return value
    }

    func currentSnapshot() -> AppConfigSnapshot {
        lock.lock()
        let value = snapshot
        lock.unlock()
        return value
    }

    func cardDescription(for type: NinjaCardType, fallback: String) -> String {
        lock.lock()
        let value = snapshot.cardDescriptions[type.rawValue] ?? fallback
        lock.unlock()
        return value
    }

    func tricksterDescription(for effect: TricksterEffect, fallback: String) -> String {
        let key = String(effect.rawValue)
        lock.lock()
        let value = snapshot.tricksterEffects[key]?.description ?? fallback
        lock.unlock()
        return value
    }

    func tricksterShortDescription(for effect: TricksterEffect, fallback: String) -> String {
        let key = String(effect.rawValue)
        lock.lock()
        let value = snapshot.tricksterEffects[key]?.shortDescription ?? fallback
        lock.unlock()
        return value
    }

    func gameParameter(_ key: String, fallback: Double) -> Double {
        lock.lock()
        let value = snapshot.gameParameters[key] ?? fallback
        lock.unlock()
        return value
    }

    func uiString(_ key: String, fallback: String) -> String {
        lock.lock()
        let value = snapshot.uiStrings[key] ?? fallback
        lock.unlock()
        return value
    }

    private func sanitizedPositiveDouble(_ raw: Double, fallback: Double, minimum: Double) -> Double {
        guard raw.isFinite, raw >= minimum else { return fallback }
        return raw
    }

    private func sanitizedPositiveInt(_ raw: Double, fallback: Int, minimum: Int) -> Int {
        let value = Int(raw.rounded())
        guard value >= minimum else { return fallback }
        return value
    }

    // MARK: - Typed Game Parameters

    var roundIntroCountdown: Int {
        let fallback = 7
        let raw = gameParameter("timing.roundIntroCountdown", fallback: Double(fallback))
        return sanitizedPositiveInt(raw, fallback: fallback, minimum: 1)
    }

    var readyCountdown: Int {
        let fallback = Constants.Timing.readyCountdown
        let raw = gameParameter("timing.readyCountdown", fallback: Double(fallback))
        return sanitizedPositiveInt(raw, fallback: fallback, minimum: 1)
    }

    var draftTime: Int {
        let fallback = Constants.Timing.draftTime
        let raw = gameParameter("timing.draftTime", fallback: Double(fallback))
        return sanitizedPositiveInt(raw, fallback: fallback, minimum: 1)
    }

    var actionTime: Int {
        let fallback = Constants.Timing.actionTime
        let raw = gameParameter("timing.actionTime", fallback: Double(fallback))
        return sanitizedPositiveInt(raw, fallback: fallback, minimum: 1)
    }

    var victoryCheckCountdown: Int {
        let fallback = 5
        let raw = gameParameter("timing.victoryCheckCountdown", fallback: Double(fallback))
        return sanitizedPositiveInt(raw, fallback: fallback, minimum: 1)
    }

    var phaseTransitionDelay: TimeInterval {
        let fallback = Constants.Timing.phaseTransitionDelay
        let raw = gameParameter("timing.phaseTransitionDelay", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var resultDisplayTime: TimeInterval {
        let fallback = Constants.Timing.resultDisplayTime
        let raw = gameParameter("timing.resultDisplayTime", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var autoSkipDelay: TimeInterval {
        let fallback = Constants.Timing.autoSkipDelay
        let raw = gameParameter("timing.autoSkipDelay", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var actionResultDisplayTime: TimeInterval {
        let fallback = Constants.Timing.actionResultDisplayTime
        let raw = gameParameter("timing.actionResultDisplayTime", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var subPhaseTransitionTime: TimeInterval {
        let fallback = Constants.Timing.subPhaseTransitionTime
        let raw = gameParameter("timing.subPhaseTransitionTime", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var phaseAutoAdvanceDelay: TimeInterval {
        let fallback: TimeInterval = 0.5
        let raw = gameParameter("timing.phaseAutoAdvanceDelay", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var cardFlipDuration: TimeInterval {
        let fallback = Constants.Animation.cardFlipDuration
        let raw = gameParameter("animation.cardFlipDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var cardMoveDuration: TimeInterval {
        let fallback = Constants.Animation.cardMoveDuration
        let raw = gameParameter("animation.cardMoveDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var fadeDuration: TimeInterval {
        let fallback = Constants.Animation.fadeDuration
        let raw = gameParameter("animation.fadeDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var springResponse: Double {
        let fallback = Constants.Animation.springResponse
        let raw = gameParameter("animation.springResponse", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var springDamping: Double {
        let fallback = Constants.Animation.springDamping
        let raw = gameParameter("animation.springDamping", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var factionRevealShuffleDuration: TimeInterval {
        let fallback: TimeInterval = 1.8
        let raw = gameParameter("animation.factionReveal.shuffleDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var factionRevealDeckSettleDuration: TimeInterval {
        let fallback: TimeInterval = 0.5
        let raw = gameParameter("animation.factionReveal.deckSettleDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var factionRevealDrawToCenterDelay: TimeInterval {
        let fallback: TimeInterval = 0.35
        let raw = gameParameter("animation.factionReveal.drawToCenterDelay", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var factionRevealDrawnHoldDuration: TimeInterval {
        let fallback: TimeInterval = 0.6
        let raw = gameParameter("animation.factionReveal.drawnHoldDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var factionRevealFlipDuration: TimeInterval {
        let fallback: TimeInterval = 0.5
        let raw = gameParameter("animation.factionReveal.flipDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var factionRevealPostRevealDelay: TimeInterval {
        let fallback: TimeInterval = 0.4
        let raw = gameParameter("animation.factionReveal.postRevealDelay", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var revealMastermindSpotlightPulseDuration: TimeInterval {
        let fallback: TimeInterval = 0.75
        let raw = gameParameter("animation.reveal.mastermindSpotlightPulseDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var revealMastermindSpotlightPulseRepeatCount: Int {
        let fallback = 4
        let raw = gameParameter("animation.reveal.mastermindSpotlightPulseRepeatCount", fallback: Double(fallback))
        return sanitizedPositiveInt(raw, fallback: fallback, minimum: 1)
    }

    var revealMastermindSpotlightHoldDuration: TimeInterval {
        let fallback: TimeInterval = 3.0
        let raw = gameParameter("animation.reveal.mastermindSpotlightHoldDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var revealMastermindSpotlightFadeOutDuration: TimeInterval {
        let fallback: TimeInterval = 0.35
        let raw = gameParameter("animation.reveal.mastermindSpotlightFadeOutDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var scoringHonorRowPulseDuration: TimeInterval {
        let fallback: TimeInterval = 0.95
        let raw = gameParameter("animation.scoring.honorRowPulseDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var scoringTokenProgressSpringResponse: Double {
        let fallback: Double = 0.5
        let raw = gameParameter("animation.scoring.tokenProgressSpringResponse", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var finishedTrophyPulseDuration: TimeInterval {
        let fallback: TimeInterval = 1.1
        let raw = gameParameter("animation.finished.trophyPulseDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var finishedHeaderRevealSpringResponse: Double {
        let fallback: Double = 0.5
        let raw = gameParameter("animation.finished.headerRevealSpringResponse", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var finishedWinnersRevealDelay: TimeInterval {
        let fallback: TimeInterval = 0.18
        let raw = gameParameter("animation.finished.winnersRevealDelay", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var finishedWinnersRevealSpringResponse: Double {
        let fallback: Double = 0.52
        let raw = gameParameter("animation.finished.winnersRevealSpringResponse", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var finishedRankingRevealDelay: TimeInterval {
        let fallback: TimeInterval = 0.16
        let raw = gameParameter("animation.finished.rankingRevealDelay", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var finishedRankingRevealDuration: TimeInterval {
        let fallback: TimeInterval = 0.28
        let raw = gameParameter("animation.finished.rankingRevealDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var finishedRankingRevealDurationReducedMotion: TimeInterval {
        let fallback: TimeInterval = 0.18
        let raw = gameParameter("animation.finished.rankingRevealDurationReducedMotion", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.01)
    }

    var logAnnouncementDuration: TimeInterval {
        let fallback: TimeInterval = 5.0
        let raw = gameParameter("log.announcementDuration", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.1)
    }

    var logPhaseDedupeWindow: TimeInterval {
        let fallback: TimeInterval = 2.0
        let raw = gameParameter("log.phaseLogDedupeWindow", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.1)
    }

    var heartbeatInterval: TimeInterval {
        let fallback: TimeInterval = 10.0
        let raw = gameParameter("network.heartbeatInterval", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 1.0)
    }

    var takeoverPromptThresholdSeconds: TimeInterval {
        let fallback: TimeInterval = max(6.0, heartbeatInterval * 1.5)
        let raw = gameParameter("network.takeoverPromptThresholdSeconds", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 3.0)
    }

    var hostFailoverThresholdSeconds: TimeInterval {
        let fallback: TimeInterval = max(12.0, takeoverPromptThresholdSeconds + 6.0)
        let raw = gameParameter("network.hostFailoverThresholdSeconds", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 6.0)
    }

    var hostElectionCooldownSeconds: TimeInterval {
        let fallback: TimeInterval = 12.0
        let raw = gameParameter("network.hostElectionCooldownSeconds", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 3.0)
    }

    var reconnectWatchdogThresholdSeconds: TimeInterval {
        let fallback: TimeInterval = 18.0
        let raw = gameParameter("network.reconnectWatchdogThresholdSeconds", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 5.0)
    }

    var reconnectWatchdogCooldownSeconds: TimeInterval {
        let fallback: TimeInterval = 30.0
        let raw = gameParameter("network.reconnectWatchdogCooldownSeconds", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 10.0)
    }

    var isolationRoundsAfterTakeover: Int {
        let fallback = 1.0
        let raw = gameParameter("network.isolationRoundsAfterTakeover", fallback: fallback)
        return max(1, Int(raw.rounded()))
    }

    var outboxFlushRetryBaseSeconds: TimeInterval {
        let fallback: TimeInterval = 1.2
        let raw = gameParameter("network.outboxFlushRetryBaseSeconds", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 0.2)
    }

    var outboxFlushRetryMaxSeconds: TimeInterval {
        let fallback: TimeInterval = 12.0
        let raw = gameParameter("network.outboxFlushRetryMaxSeconds", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 1.0)
    }

    var submissionWriteTimeoutSeconds: TimeInterval {
        let fallback: TimeInterval = 4.5
        let raw = gameParameter("network.submissionWriteTimeoutSeconds", fallback: fallback)
        return sanitizedPositiveDouble(raw, fallback: fallback, minimum: 1.0)
    }

    var logBackfillLimit: Int {
        let fallback = 120.0
        let raw = gameParameter("network.logBackfillLimit", fallback: fallback)
        return max(20, Int(raw.rounded()))
    }

    var waitingRoomTestControlsEnabled: Bool {
        let fallback = 1.0
        let raw = gameParameter("feature.waitingRoomTestControlsEnabled", fallback: fallback)
        return raw.isFinite && raw >= 0.5
    }
}

// MARK: - RemoteConfigService

final class RemoteConfigService {
    static let shared = RemoteConfigService()

    private enum CacheKeys {
        static let snapshotData = "remote_config.snapshot_data"
        static let version = "remote_config.version"
    }

    private let firestoreService: FirestoreService
    private let userDefaults: UserDefaults
    private let store: AppConfigStore

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private let bootstrapLock = NSLock()
    private var hasBootstrapped = false

    init(
        firestoreService: FirestoreService = FirestoreService(),
        userDefaults: UserDefaults = .standard,
        store: AppConfigStore = .shared
    ) {
        self.firestoreService = firestoreService
        self.userDefaults = userDefaults
        self.store = store
    }

    func bootstrap() async {
        guard markBootstrapStarted() else { return }

        loadCachedOrBundled()
        await refreshFromRemote()
    }

    func refreshFromRemote() async {
        do {
            guard let raw = try await firestoreService.fetchLatestAppConfig() else {
                try await seedRemoteWithCurrentSnapshot()
                return
            }

            let remoteSnapshot = try decodeSnapshot(from: raw).merged(with: .bundledDefault)
            let localVersion = userDefaults.integer(forKey: CacheKeys.version)
            let hasCachedSnapshot = userDefaults.data(forKey: CacheKeys.snapshotData) != nil

            guard !hasCachedSnapshot || remoteSnapshot.version != localVersion else {
                Logger.database("Remote config version unchanged: v\(remoteSnapshot.version)")
                return
            }

            store.replace(with: remoteSnapshot)
            try persist(snapshot: remoteSnapshot)
            Logger.info("Remote config updated to v\(remoteSnapshot.version)")
        } catch {
            Logger.warning("Remote config refresh failed: \(error.localizedDescription)")
        }
    }

    private func loadCachedOrBundled() {
        if let cached = loadCachedSnapshot() {
            store.replace(with: cached.merged(with: .bundledDefault))
            Logger.database("Loaded cached app config v\(cached.version)")
            return
        }

        let fallback = AppConfigSnapshot.bundledDefault
        store.replace(with: fallback)
        try? persist(snapshot: fallback)
        Logger.database("Loaded bundled app config v\(fallback.version)")
    }

    private func decodeSnapshot(from raw: [String: Any]) throws -> AppConfigSnapshot {
        let jsonData = try JSONSerialization.data(withJSONObject: raw)
        return try decoder.decode(AppConfigSnapshot.self, from: jsonData)
    }

    private func encodeSnapshotAsDictionary(_ snapshot: AppConfigSnapshot) throws -> [String: Any] {
        let jsonData = try encoder.encode(snapshot)
        guard let object = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw NSError(
                domain: "RemoteConfigService",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to encode app config snapshot dictionary"]
            )
        }
        return object
    }

    private func loadCachedSnapshot() -> AppConfigSnapshot? {
        guard let data = userDefaults.data(forKey: CacheKeys.snapshotData) else {
            return nil
        }

        return try? decoder.decode(AppConfigSnapshot.self, from: data)
    }

    private func persist(snapshot: AppConfigSnapshot) throws {
        let data = try encoder.encode(snapshot)
        userDefaults.set(data, forKey: CacheKeys.snapshotData)
        userDefaults.set(snapshot.version, forKey: CacheKeys.version)
    }

    private func seedRemoteWithCurrentSnapshot() async throws {
        let snapshot = store.currentSnapshot()
        let data = try encodeSnapshotAsDictionary(snapshot)
        try await firestoreService.setLatestAppConfig(data, merge: false)
        Logger.info("Remote app config missing; seeded /appConfig/latest with local snapshot v\(snapshot.version)")
    }

    private func markBootstrapStarted() -> Bool {
        bootstrapLock.lock()
        defer { bootstrapLock.unlock() }

        guard !hasBootstrapped else { return false }
        hasBootstrapped = true
        return true
    }
}
