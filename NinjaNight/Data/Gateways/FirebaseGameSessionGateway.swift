//
//  FirebaseGameSessionGateway.swift
//  NinjaNight
//
//  Firebase 遊戲會話 Gateway
//  - Host: 讀寫 state/progress，讀 submissions
//  - Client: 讀 state/progress，寫 submissions
//

import Foundation
@preconcurrency import FirebaseDatabase

// MARK: - Implementation

@MainActor
final class FirebaseGameSessionGateway: GameSessionGateway, @unchecked Sendable {
    
    // MARK: - Properties
    
    let gameId: String
    let playerId: String
    private(set) var isHost: Bool

    private let database: DatabaseReference
    private let connectedInfoRef: DatabaseReference
    private let discardPileService: DiscardPileServiceProtocol
    private var firebaseLogService: FirebaseGameLogServiceProtocol!  // 延遲初始化，需要傳入 self
    private let honorTokenService: HonorTokenServiceProtocol
    private let outboxStore: SubmissionOutboxStore
    private var isRealtimeConnected = true
    private var stateHandle: DatabaseHandle?
    private var progressHandle: DatabaseHandle?
    private var handHandle: DatabaseHandle?
    private var publicPlayersHandle: DatabaseHandle?  // 🆕
    private var presenceHandle: DatabaseHandle?
    private var connectedInfoHandle: DatabaseHandle?
    private var submissionHandles: [String: DatabaseHandle] = [:]
    private var logsHandle: DatabaseHandle?
    private var executionQueueHandle: DatabaseHandle?  // P1-2: 執行佇列觀察
    private var hostControlHandle: DatabaseHandle?
    private var presenceHeartbeatTimer: Timer?
    private var flushRetryTask: Task<Void, Never>?
    private var logBackfillTask: Task<Void, Never>?
    private var isFlushingOutbox = false
    private var consecutiveFlushRetryCount = 0
    private var deliveredLogIds: Set<UUID> = []
    
    private var stateContinuation: AsyncStream<SyncGameState>.Continuation?
    private var progressContinuation: AsyncStream<GameProgress>.Continuation?
    private var handContinuation: AsyncStream<[NinjaCard]>.Continuation?
    private var publicPlayersContinuation: AsyncStream<[String: PublicPlayerData]>.Continuation?  // 🆕
    private var presenceContinuation: AsyncStream<[String: PlayerPresence]>.Continuation?
    private var submissionContinuation: AsyncStream<(String, GameSubmission)>.Continuation?
    private var logsContinuation: AsyncStream<GameLogEntry>.Continuation?
    private var executionQueueContinuation: AsyncStream<[ExecutionQueueEntry]>.Continuation?
    private var hostControlContinuation: AsyncStream<HostControlState>.Continuation?
    private var outboxCountContinuation: AsyncStream<Int>.Continuation?
    
    // MARK: - Streams
    
    private(set) var currentState: SyncGameState? // 🆕
    private(set) var currentHostControl: HostControlState?
    
    private(set) lazy var stateStream: AsyncStream<SyncGameState> = {
        AsyncStream { [weak self] continuation in
            self?.stateContinuation = continuation
        }
    }()
    
    private(set) lazy var progressStream: AsyncStream<GameProgress> = {
        AsyncStream { [weak self] continuation in
            self?.progressContinuation = continuation
        }
    }()
    
    private(set) lazy var handStream: AsyncStream<[NinjaCard]> = {
        AsyncStream { [weak self] continuation in
            self?.handContinuation = continuation
        }
    }()
    
    private(set) lazy var publicPlayersStream: AsyncStream<[String: PublicPlayerData]> = {
        AsyncStream { [weak self] continuation in
            self?.publicPlayersContinuation = continuation
        }
    }()

    private(set) lazy var presenceStream: AsyncStream<[String: PlayerPresence]> = {
        AsyncStream { [weak self] continuation in
            self?.presenceContinuation = continuation
        }
    }()
    
    private(set) lazy var logsStream: AsyncStream<GameLogEntry> = {
        AsyncStream { [weak self] continuation in
            self?.logsContinuation = continuation
        }
    }()
    
    private(set) lazy var executionQueueStream: AsyncStream<[ExecutionQueueEntry]> = {
        AsyncStream { [weak self] continuation in
            self?.executionQueueContinuation = continuation
        }
    }()

    private(set) lazy var hostControlStream: AsyncStream<HostControlState> = {
        AsyncStream { [weak self] continuation in
            self?.hostControlContinuation = continuation
        }
    }()

    private(set) lazy var outboxCountStream: AsyncStream<Int> = {
        AsyncStream { [weak self] continuation in
            self?.outboxCountContinuation = continuation
        }
    }()
    
    // MARK: - Initialization
    
    init(gameId: String, playerId: String, isHost: Bool) {
        self.gameId = gameId
        self.playerId = playerId
        self.isHost = isHost
        self.outboxStore = SubmissionOutboxStore(gameId: gameId, playerId: playerId)

        // 使用正確的區域 URL（asia-southeast1）
        let databaseURL = Constants.Firebase.realtimeDatabaseURL
        self.database = Database.database(url: databaseURL).reference()
        self.connectedInfoRef = Database.database(url: databaseURL).reference(withPath: ".info/connected")

        // 初始化子服務
        self.discardPileService = DiscardPileService(
            database: database,
            gameId: gameId,
            isHost: isHost
        )

        self.firebaseLogService = FirebaseGameLogService(
            database: database,
            gameId: gameId,
            isHost: isHost
        )

        self.honorTokenService = HonorTokenService(
            database: database,
            gameId: gameId,
            isHost: isHost,
            myPlayerId: playerId
        )

        Logger.gameImportant("🔄 FirebaseGameSessionGateway initialized (host: \(isHost))")
    }
    
    // MARK: - Lifecycle
    
    func start() async throws {
        Logger.gameImportant("🚀 FirebaseGameSessionGateway starting...")

        // 0. 監測與 RTDB 的即時連線狀態（供 Outbox 判斷）
        startConnectedInfoObserver()
        
        // 1. 觀察遊戲狀態
        startStateObserver()
        
        // 2. 觀察進度
        startProgressObserver()
        
        // 3. 觀察我的手牌
        startHandObserver()
        
        // 4. 觀察公開玩家資料
        startPublicPlayersObserver()
        
        // 5. 觀察遊戲日誌
        startLogsObserver()
        
        // 6. 觀察執行佇列（非 Host 用）
        startExecutionQueueObserver()

        // 6.5 觀察 Host 控制狀態（Host 轉移）
        startHostControlObserver()

        // 7. 觀察 presence + 註冊自己的 presence（供 Host 斷線接管）
        startPresenceObserver()
        setupSelfPresence()

        publishOutboxCount()
        
        Logger.gameImportant("✅ FirebaseGameSessionGateway started")
    }
    
    func stop() {
        // 移除所有觀察者
        if let handle = stateHandle {
            database.child(FirebasePaths.state(gameId)).removeObserver(withHandle: handle)
        }
        if let handle = progressHandle {
            database.child(FirebasePaths.progress(gameId)).removeObserver(withHandle: handle)
        }
        if let handle = handHandle {
            database.child(FirebasePaths.playerHand(gameId, playerId)).removeObserver(withHandle: handle)
        }
        if let handle = publicPlayersHandle {
            database.child(FirebasePaths.publicPlayers(gameId)).removeObserver(withHandle: handle)
        }
        if let handle = presenceHandle {
            database.child(FirebasePaths.presenceRoot(gameId)).removeObserver(withHandle: handle)
        }
        if let handle = connectedInfoHandle {
            connectedInfoRef.removeObserver(withHandle: handle)
        }
        if let handle = logsHandle {
            database.child(FirebasePaths.logs(gameId)).removeObserver(withHandle: handle)
        }
        if let handle = executionQueueHandle {
            database.child(FirebasePaths.executionQueue(gameId)).removeObserver(withHandle: handle)
        }
        if let handle = hostControlHandle {
            database.child(FirebasePaths.hostControl(gameId)).removeObserver(withHandle: handle)
        }
        for (_, handle) in submissionHandles {
            database.removeObserver(withHandle: handle)
        }
        
        stateContinuation?.finish()
        progressContinuation?.finish()
        handContinuation?.finish()
        publicPlayersContinuation?.finish()
        presenceContinuation?.finish()
        submissionContinuation?.finish()
        logsContinuation?.finish()
        executionQueueContinuation?.finish()
        hostControlContinuation?.finish()
        outboxCountContinuation?.finish()
        presenceHeartbeatTimer?.invalidate()
        presenceHeartbeatTimer = nil
        flushRetryTask?.cancel()
        flushRetryTask = nil
        logBackfillTask?.cancel()
        logBackfillTask = nil
        isFlushingOutbox = false
        consecutiveFlushRetryCount = 0
        deliveredLogIds.removeAll()
        setSelfPresenceDisconnected()
        
        Logger.gameImportant("🛑 FirebaseGameSessionGateway stopped")
    }

    /// 重連後主動拉取一次快照，縮短 observer 恢復時間
    func resyncSnapshot() async throws {
        Logger.network("🔄 [Resync] Pulling state/progress/hand/publicPlayers/executionQueue")

        async let stateSnapshot = RealtimeDatabaseAccessor.snapshot(at: FirebasePaths.state(gameId))
        async let progressSnapshot = RealtimeDatabaseAccessor.snapshot(at: FirebasePaths.progress(gameId))
        async let handSnapshot = RealtimeDatabaseAccessor.snapshot(at: FirebasePaths.playerHand(gameId, playerId))
        async let publicPlayersSnapshot = RealtimeDatabaseAccessor.snapshot(at: FirebasePaths.publicPlayers(gameId))
        async let executionQueueSnapshot = RealtimeDatabaseAccessor.snapshot(at: FirebasePaths.executionQueue(gameId))

        let (stateSnap, progressSnap, handSnap, publicSnap, queueSnap) = try await (
            stateSnapshot,
            progressSnapshot,
            handSnapshot,
            publicPlayersSnapshot,
            executionQueueSnapshot
        )

        if let stateData = stateSnap.value as? [String: Any] {
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: stateData)
                let state = try JSONDecoder().decode(SyncGameState.self, from: jsonData)
                currentState = state
                stateContinuation?.yield(state)
            } catch {
                Logger.error("❌ [Resync] Failed to decode state: \(error)")
            }
        }

        if let progressData = progressSnap.value as? [String: Any] {
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: progressData)
                let progress = try JSONDecoder().decode(GameProgress.self, from: jsonData)
                progressContinuation?.yield(progress)
            } catch {
                Logger.error("❌ [Resync] Failed to decode progress: \(error)")
            }
        }

        if let handData = handSnap.value as? [[String: Any]] {
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: handData)
                let hand = try JSONDecoder().decode([NinjaCard].self, from: jsonData)
                handContinuation?.yield(hand)
            } catch {
                Logger.error("❌ [Resync] Failed to decode hand: \(error)")
            }
        } else {
            handContinuation?.yield([])
        }

        if let publicPlayersData = publicSnap.value as? [String: Any] {
            publicPlayersContinuation?.yield(decodePublicPlayers(from: publicPlayersData))
        } else {
            publicPlayersContinuation?.yield([:])
        }

        if let queueData = queueSnap.value as? [[String: Any]] {
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: queueData)
                let queue = try JSONDecoder().decode([ExecutionQueueEntry].self, from: jsonData)
                executionQueueContinuation?.yield(queue)
            } catch {
                Logger.error("❌ [Resync] Failed to decode executionQueue: \(error)")
            }
        } else {
            executionQueueContinuation?.yield([])
        }

        Logger.network("✅ [Resync] Snapshot synchronized")
    }

    func flushQueuedSubmissions() async throws {
        guard !isFlushingOutbox else { return }
        isFlushingOutbox = true
        defer { isFlushingOutbox = false }

        guard isRealtimeConnected else {
            Logger.network("📦 [Outbox] Skip flush while disconnected")
            return
        }

        guard !outboxStore.isEmpty else {
            publishOutboxCount()
            resetOutboxRetryState()
            return
        }

        var delivered = 0
        var dropped = 0

        Logger.gameImportant("📦 [Outbox] Flushing \(outboxStore.count) queued submissions")

        while isRealtimeConnected, let envelope = outboxStore.peekFirst() {
            let currentFingerprint = SubmissionStateFingerprint.from(state: currentState)

            // 避免把過期操作送到新階段
            guard envelope.stateFingerprint.isCompatible(with: currentFingerprint) else {
                dropped += 1
                outboxStore.removeFirst()
                Logger.gameImportant(
                    "⏭️ [Outbox] Dropped stale submission: \(envelope.submission.type) id=\(envelope.submission.id)"
                )
                continue
            }

            var attempt = envelope
            attempt.markAttempt()
            outboxStore.replaceFirst(with: attempt)

            do {
                try await writeSubmissionNowWithTimeout(envelope.submission)
                outboxStore.removeFirst()
                delivered += 1
                consecutiveFlushRetryCount = 0
            } catch {
                // 仍離線或網路抖動：保留在佇列，等下次 flush
                if shouldQueueSubmission(after: error) {
                    Logger.warning("⚠️ [Outbox] Flush paused by transient error: \(error.localizedDescription)")
                    scheduleOutboxRetry()
                    break
                }

                // 非暫時性錯誤：避免整個佇列阻塞，丟棄該筆
                dropped += 1
                outboxStore.removeFirst()
                Logger.error("❌ [Outbox] Dropped invalid submission during flush: \(error)")
            }
        }

        publishOutboxCount()
        if outboxStore.isEmpty {
            resetOutboxRetryState()
        }
        Logger.gameImportant("📦 [Outbox] Flush done: delivered=\(delivered), dropped=\(dropped), remaining=\(outboxStore.count)")
    }
    
    // MARK: - State Observers

    private func startConnectedInfoObserver() {
        connectedInfoHandle = connectedInfoRef.observe(.value) { [weak self] snapshot in
            guard let self else { return }
            let connected = snapshot.value as? Bool ?? false
            if self.isRealtimeConnected != connected {
                self.isRealtimeConnected = connected
                Logger.network("🔌 [Sync] RTDB connected=\(connected)")
                if connected {
                    self.scheduleImmediateOutboxFlush()
                    self.scheduleLogsBackfill()
                } else {
                    self.flushRetryTask?.cancel()
                    self.flushRetryTask = nil
                    self.logBackfillTask?.cancel()
                    self.logBackfillTask = nil
                }
            }
        }
    }

    private func startStateObserver() {
        let ref = database.child(FirebasePaths.state(gameId))
        stateHandle = ref.observe(.value) { [weak self] snapshot in
            guard let data = snapshot.value as? [String: Any] else { return }
            
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: data)
                let state = try JSONDecoder().decode(SyncGameState.self, from: jsonData)
                Logger.gameImportant("📥 State updated: phase=\(state.phase), round=\(state.round)")
                self?.currentState = state // 🆕 Cache state
                self?.stateContinuation?.yield(state)
            } catch {
                Logger.error("❌ Failed to decode state: \(error)")
            }
        }
    }
    
    private func startProgressObserver() {
        let ref = database.child(FirebasePaths.progress(gameId))
        progressHandle = ref.observe(.value) { [weak self] snapshot in
            guard let data = snapshot.value as? [String: Any] else { return }
            
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: data)
                let progress = try JSONDecoder().decode(GameProgress.self, from: jsonData)
                Logger.game("📊 Progress: \(progress.completed.count)/\(progress.required.count)")
                self?.progressContinuation?.yield(progress)
            } catch {
                Logger.error("❌ Failed to decode progress: \(error)")
            }
        }
    }
    
    private func startHandObserver() {
        let ref = database.child(FirebasePaths.playerHand(gameId, playerId))
        handHandle = ref.observe(.value) { [weak self] snapshot in
            guard let data = snapshot.value as? [[String: Any]] else {
                self?.handContinuation?.yield([])
                return
            }
            
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: data)
                let cards = try JSONDecoder().decode([NinjaCard].self, from: jsonData)
                Logger.game("🎴 Hand updated: \(cards.count) cards")
                self?.handContinuation?.yield(cards)
            } catch {
                Logger.error("❌ Failed to decode hand: \(error)")
            }
        }
    }
    
    private func startPublicPlayersObserver() {
        let ref = database.child(FirebasePaths.publicPlayers(gameId))
        publicPlayersHandle = ref.observe(.value) { [weak self] snapshot in
            guard let data = snapshot.value as? [String: Any] else {
                Logger.gameImportant("⚠️ [Observer] publicPlayers snapshot is nil or empty")
                self?.publicPlayersContinuation?.yield([:])
                return
            }
            
            Logger.gameImportant("🔔 [Observer] publicPlayers updated, \(data.count) players in snapshot")
            let publicPlayers = self?.decodePublicPlayers(from: data) ?? [:]
            Logger.gameImportant("👥 Public players updated: \(publicPlayers.count) players, total tokens: \(publicPlayers.values.reduce(0) { $0 + $1.honorTokenCount })")
            self?.publicPlayersContinuation?.yield(publicPlayers)
        }
    }

    private func startPresenceObserver() {
        let ref = database.child(FirebasePaths.presenceRoot(gameId))
        presenceHandle = ref.observe(.value) { [weak self] snapshot in
            guard let self else { return }
            guard let raw = snapshot.value as? [String: Any] else {
                self.presenceContinuation?.yield([:])
                return
            }
            self.presenceContinuation?.yield(self.decodePresenceMap(from: raw))
        }
    }

    private func decodePresenceMap(from raw: [String: Any]) -> [String: PlayerPresence] {
        var map: [String: PlayerPresence] = [:]

        for (playerId, payload) in raw {
            guard let dict = payload as? [String: Any] else { continue }
            let connected = dict["isConnected"] as? Bool ?? false
            let lastSeen = Self.decodePresenceDate(dict["lastSeen"])
            map[playerId] = PlayerPresence(isConnected: connected, lastSeen: lastSeen)
        }

        return map
    }

    private nonisolated static func decodePresenceDate(_ rawValue: Any?) -> Date {
        if let ms = rawValue as? Double {
            return Date(timeIntervalSince1970: ms / 1000.0)
        }
        if let ms = rawValue as? Int {
            return Date(timeIntervalSince1970: Double(ms) / 1000.0)
        }
        if let ms = rawValue as? Int64 {
            return Date(timeIntervalSince1970: Double(ms) / 1000.0)
        }
        return Date()
    }

    private nonisolated static func decodeHostControl(from raw: [String: Any]) -> HostControlState? {
        let hostId = raw["activeHostId"] as? String ?? ""
        guard !hostId.isEmpty else { return nil }

        let epoch = Self.decodeInt(from: raw["hostEpoch"], fallback: 1)
        let updatedAt = Self.decodePresenceDate(raw["updatedAt"])
        return HostControlState(activeHostId: hostId, hostEpoch: epoch, updatedAt: updatedAt)
    }

    private func setupSelfPresence() {
        let ref = database.child(FirebasePaths.presence(gameId, playerId))
        let offlinePayload: [String: Any] = [
            "isConnected": false,
            "lastSeen": ServerValue.timestamp()
        ]
        let onlinePayload: [String: Any] = [
            "isConnected": true,
            "lastSeen": ServerValue.timestamp()
        ]

        ref.onDisconnectSetValue(offlinePayload)
        ref.setValue(onlinePayload)

        presenceHeartbeatTimer?.invalidate()
        presenceHeartbeatTimer = Timer.scheduledTimer(withTimeInterval: AppConfigStore.shared.heartbeatInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.sendPresenceHeartbeat()
            }
        }
    }

    private func sendPresenceHeartbeat() {
        let ref = database.child(FirebasePaths.presence(gameId, playerId))
        let payload: [String: Any] = [
            "isConnected": true,
            "lastSeen": ServerValue.timestamp()
        ]
        ref.updateChildValues(payload)
    }

    private func setSelfPresenceDisconnected() {
        let ref = database.child(FirebasePaths.presence(gameId, playerId))
        let payload: [String: Any] = [
            "isConnected": false,
            "lastSeen": ServerValue.timestamp()
        ]
        ref.setValue(payload)
    }

    private func decodePublicPlayers(from rawData: [String: Any]) -> [String: PublicPlayerData] {
        var publicPlayers: [String: PublicPlayerData] = [:]

        for (playerId, playerData) in rawData {
            guard let playerDict = playerData as? [String: Any] else { continue }

            if let tokensRaw = playerDict["honorTokens"] {
                Logger.gameImportant("🔔 [Observer] \(playerId) has honorTokens: \(type(of: tokensRaw))")
            }

            if let publicData = PublicPlayerData.from(playerId: playerId, dict: playerDict) {
                publicPlayers[playerId] = publicData
                if publicData.honorTokenCount > 0 {
                    Logger.gameImportant("🔔 [Observer] \(playerId) parsed \(publicData.honorTokenCount) tokens = \(publicData.honorScore) pts")
                }
            }
        }

        return publicPlayers
    }
    
    private func startLogsObserver() {
        let ref = database.child(FirebasePaths.logs(gameId))
        // 只監聽新增的日誌（childAdded）
        logsHandle = ref.observe(.childAdded) { [weak self] snapshot in
            guard let data = snapshot.value as? [String: Any] else { return }
            
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: data)
                let entry = try JSONDecoder().decode(GameLogEntry.self, from: jsonData)
                self?.emitLogEntryIfNeeded(entry)
            } catch {
                Logger.error("❌ Failed to decode log entry: \(error)")
            }
        }
    }
    
    private func startExecutionQueueObserver() {
        let ref = database.child(FirebasePaths.executionQueue(gameId))
        executionQueueHandle = ref.observe(.value) { [weak self] snapshot in
            // 佇列被清除時 → 空陣列
            guard let data = snapshot.value as? [[String: Any]] else {
                self?.executionQueueContinuation?.yield([])
                return
            }
            
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: data)
                let entries = try JSONDecoder().decode([ExecutionQueueEntry].self, from: jsonData)
                Logger.game("📥 ExecutionQueue updated: \(entries.count) entries")
                self?.executionQueueContinuation?.yield(entries)
            } catch {
                Logger.error("❌ Failed to decode execution queue: \(error)")
            }
        }
    }

    private func startHostControlObserver() {
        let ref = database.child(FirebasePaths.hostControl(gameId))
        hostControlHandle = ref.observe(.value) { [weak self] snapshot in
            guard let self else { return }
            guard let raw = snapshot.value as? [String: Any],
                  let state = Self.decodeHostControl(from: raw) else {
                return
            }

            self.currentHostControl = state
            self.hostControlContinuation?.yield(state)
        }
    }
    
    // MARK: - Host Methods
    
    func updateState(_ state: SyncGameState) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }

        var mergedState = state
        if mergedState.roundParticipation == nil {
            mergedState.roundParticipation = currentState?.roundParticipation
        }

        let data = try encodeToDict(mergedState)
        try await database.child(FirebasePaths.state(gameId)).setValue(data)
        Logger.gameImportant("📤 State written: phase=\(mergedState.phase)")
    }
    
    func updateProgress(_ progress: GameProgress) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let data = try encodeToDict(progress)
        try await database.child(FirebasePaths.progress(gameId)).setValue(data)
        Logger.game("📤 Progress written: \(progress.completed.count)/\(progress.required.count)")
    }
    
    func updatePlayerHand(_ playerId: String, cards: [NinjaCard]) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let data = try cards.map { try encodeToDict($0) }
        try await database.child(FirebasePaths.playerHand(gameId, playerId)).setValue(data)
        
        // 同步更新公開資料中的手牌數量
        try await database.child(FirebasePaths.playerPublic(gameId, playerId))
            .child("handCount").setValue(cards.count)
        
        Logger.game("📤 Hand written for \(playerId): \(cards.count) cards")
    }
    
    func updatePlayerFaction(_ playerId: String, faction: PlayerFaction) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let data = try encodeToDict(faction)
        try await database.child(FirebasePaths.playerFaction(gameId, playerId)).setValue(data)
        Logger.game("📤 Faction written for \(playerId): \(faction.displayName)")
    }

    func clearPlayerRoundData(_ playerId: String) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }

        try await updatePlayerHand(playerId, cards: [])
        try await database.child(FirebasePaths.playerFaction(gameId, playerId)).removeValue()
        Logger.game("🧹 Cleared round data for \(playerId) (hand + faction)")
    }
    
    func updatePlayerAlive(_ playerId: String, isAlive: Bool) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        try await database.child(FirebasePaths.playerAlive(gameId, playerId)).setValue(isAlive)
        
        // 同步更新公開資料中的存活狀態
        try await database.child(FirebasePaths.playerPublic(gameId, playerId))
            .child("isAlive").setValue(isAlive)
        
        Logger.gameImportant("🔫 Player \(playerId) isAlive = \(isAlive)")
    }
    
    func updatePublicPlayerData(_ data: PublicPlayerData) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let encoded = try encodeToDict(data)
        try await database.child(FirebasePaths.playerPublic(gameId, data.playerId)).setValue(encoded)
        Logger.game("👤 Public data updated for \(data.playerId): hand=\(data.handCount), alive=\(data.isAlive)")
    }
    
    /// 標記玩家為百變者目標
    func markAsShapeshifterTarget(_ playerId: String) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let path = FirebasePaths.playerPublic(gameId, playerId) + "/shapeshifterTargeted"
        try await database.child(path).setValue(true)
        Logger.gameImportant("🔄 [Shapeshifter] Marked \(playerId) as target")
    }
    
    func initializePublicPlayersData(_ players: [Player]) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        // 1. 讀取現有的 honorTokens（避免被重置）
        let existingTokens = try await readExistingPlayerTokens()
        
        var allData: [String: Any] = [:]
        for player in players {
            let playerTokens = existingTokens[player.id] ?? []
            let publicData = PublicPlayerData(
                playerId: player.id,
                handCount: player.hand.count,
                isAlive: player.isAlive,
                isFactionRevealed: false,
                revealedFaction: nil,
                revealedFactionNumber: nil,
                honorTokens: playerTokens
            )
            allData[player.id] = try encodeToDict(publicData)
            
            // 🔧 Debug: 顯示每個玩家的 tokens 狀態
            if !playerTokens.isEmpty {
                Logger.game("🔍 [initPublicPlayers] Writing \(player.id) with \(playerTokens.count) tokens")
            }
        }
        
        try await database.child(FirebasePaths.publicPlayers(gameId)).setValue(allData)
        let totalTokens = existingTokens.values.reduce(0) { $0 + $1.count }
        Logger.gameImportant("👥 Initialized public data for \(players.count) players (preserved \(totalTokens) tokens from \(existingTokens.count) players)")
    }
    
    /// 讀取 Firebase 中現有玩家的 honorTokens
    private func readExistingPlayerTokens() async throws -> [String: [HonorToken]] {
        let publicPlayersPath = FirebasePaths.publicPlayers(gameId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: publicPlayersPath)

        var existingTokens: [String: [HonorToken]] = [:]
        if let playersData = snapshot.value as? [String: Any] {
            Logger.game("🔍 [initPublicPlayers] Found \(playersData.count) players in Firebase")
            for (playerId, playerData) in playersData {
                if let playerDict = playerData as? [String: Any] {
                    // 🔧 Debug: 顯示原始 honorTokens 資料
                    if let tokensRaw = playerDict["honorTokens"] {
                        Logger.gameImportant("🔍 [initPublicPlayers] Player \(playerId) honorTokens raw type: \(type(of: tokensRaw))")
                    }

                    // 🔧 使用 Helper 方法解析標記
                    let tokens = Self.parseHonorTokens(from: playerDict)
                    if !tokens.isEmpty {
                        existingTokens[playerId] = tokens
                        Logger.gameImportant("🔍 [initPublicPlayers] Player \(playerId) preserved \(tokens.count) tokens")
                    } else if playerDict["honorTokens"] != nil {
                        Logger.warning("⚠️ [initPublicPlayers] Player \(playerId) honorTokens exists but failed to parse")
                    }
                }
            }
        } else {
            Logger.game("🔍 [initPublicPlayers] No existing players data in Firebase")
        }

        Logger.game("🔍 [initPublicPlayers] Total existingTokens entries: \(existingTokens.count)")
        return existingTokens
    }

    /// Host 讀取指定玩家的流派
    func getPlayerFaction(_ playerId: String) async throws -> PlayerFaction {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let factionPath = FirebasePaths.playerFaction(gameId, playerId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: factionPath)
        guard let data = snapshot.value as? [String: Any] else {
            throw GameSyncError.dataNotFound
        }
        
        let jsonData = try JSONSerialization.data(withJSONObject: data)
        return try JSONDecoder().decode(PlayerFaction.self, from: jsonData)
    }
    
    /// Host 讀取指定玩家的手牌
    func getPlayerHandForHost(_ playerId: String) async throws -> [NinjaCard] {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let handPath = FirebasePaths.playerHand(gameId, playerId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: handPath)
        guard let data = snapshot.value as? [[String: Any]] else {
            return []
        }
        
        return try data.compactMap { dict -> NinjaCard? in
            let jsonData = try JSONSerialization.data(withJSONObject: dict)
            return try JSONDecoder().decode(NinjaCard.self, from: jsonData)
        }
    }
    
    /// Host 讀取所有玩家的輪抽選擇
    func getAllDraftSelections() async throws -> [String: SubmissionData.DraftData] {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let submissionsPath = FirebasePaths.allSubmissions(gameId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: submissionsPath)
        Logger.gameImportant("📥 getAllDraftSelections raw: \(String(describing: snapshot.value))")
        
        guard let data = snapshot.value as? [String: [String: Any]] else {
            Logger.error("❌ getAllDraftSelections: snapshot.value is not [String: [String: Any]]")
            return [:]
        }
        
        Logger.gameImportant("📥 getAllDraftSelections found \(data.count) submissions")
        
        var selections: [String: SubmissionData.DraftData] = [:]
        
        for (playerId, submissionDict) in data {
            Logger.gameImportant("📥 Processing submission for \(playerId): type=\(submissionDict["type"] ?? "nil")")
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: submissionDict)
                let submission = try JSONDecoder().decode(GameSubmission.self, from: jsonData)
                
                if case .draft(let draftData) = submission.data {
                    selections[playerId] = draftData
                    Logger.gameImportant("✅ Got draft selection for \(playerId)")
                } else {
                    Logger.gameImportant("⚠️ Submission for \(playerId) is not draft type: \(submission.data)")
                }
            } catch {
                Logger.error("❌ Failed to decode submission for \(playerId): \(error)")
            }
        }
        
        return selections
    }
    
    /// 保存玩家保留的牌（用於輪抽之間暫存）
    func saveKeptCard(_ playerId: String, card: NinjaCard, round: Int) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let path = "\(FirebasePaths.game(gameId))/keptCards/\(playerId)/round\(round)"
        let data = try encodeToDict(card)
        try await database.child(path).setValue(data)
        Logger.game("📤 Kept card saved for \(playerId) round \(round)")
    }
    
    /// 讀取玩家保留的牌
    func getKeptCard(_ playerId: String, round: Int) async throws -> NinjaCard? {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let path = "\(FirebasePaths.game(gameId))/keptCards/\(playerId)/round\(round)"
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: path)
        
        guard let data = snapshot.value as? [String: Any] else {
            return nil
        }
        
        let jsonData = try JSONSerialization.data(withJSONObject: data)
        return try JSONDecoder().decode(NinjaCard.self, from: jsonData)
    }
    
    /// 清除玩家的保留牌記錄
    func clearKeptCards(_ playerId: String) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let path = "\(FirebasePaths.game(gameId))/keptCards/\(playerId)"
        try await database.child(path).removeValue()
        Logger.game("📤 Kept cards cleared for \(playerId)")
    }
    
    func observeSubmissions() -> AsyncStream<(String, GameSubmission)> {
        AsyncStream { [weak self] continuation in
            guard let self = self, self.isHost else {
                continuation.finish()
                return
            }
            
            self.submissionContinuation = continuation
            
            let ref = self.database.child(FirebasePaths.allSubmissions(self.gameId))
            
            // 處理 submission 的共用邏輯
            let handleSnapshot: (DataSnapshot) -> Void = { snapshot in
                guard let data = snapshot.value as? [String: Any] else { return }
                
                let playerId = snapshot.key
                
                do {
                    let jsonData = try JSONSerialization.data(withJSONObject: data)
                    let submission = try JSONDecoder().decode(GameSubmission.self, from: jsonData)
                    Logger.game("📥 Submission from \(playerId): \(submission.type)")
                    continuation.yield((playerId, submission))
                } catch {
                    Logger.error("❌ Failed to decode submission: \(error)")
                }
            }
            
            // 監聽新增（第一次提交）
            let addHandle = ref.observe(.childAdded, with: handleSnapshot)
            self.submissionHandles["added"] = addHandle
            
            // 監聽更新（路徑已存在時的再次提交）
            let changeHandle = ref.observe(.childChanged, with: handleSnapshot)
            self.submissionHandles["changed"] = changeHandle
        }
    }
    
    func clearSubmission(_ playerId: String) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        try await database.child(FirebasePaths.submission(gameId, playerId)).removeValue()
    }
    
    // MARK: - Client Methods
    
    func submitAction(_ submission: GameSubmission) async throws {
        let fingerprint = SubmissionStateFingerprint.from(state: currentState)
        let envelope = SubmissionEnvelope(submission: submission, stateFingerprint: fingerprint)

        // 離線時直接排隊
        guard isRealtimeConnected else {
            outboxStore.enqueue(envelope)
            publishOutboxCount()
            Logger.gameImportant("📦 [Outbox] Queued while offline: \(submission.type)")
            return
        }

        do {
            try await writeSubmissionNowWithTimeout(submission)
        } catch {
            // 網路瞬斷或 SDK 暫時錯誤時，轉入 outbox
            if shouldQueueSubmission(after: error) {
                outboxStore.enqueue(envelope)
                publishOutboxCount()
                Logger.warning("⚠️ [Outbox] Submission queued after write error: \(submission.type)")
                return
            }
            throw error
        }
    }
    
    /// Host 為指定玩家提交動作（用於 Mock 玩家）
    func submitActionForPlayer(_ playerId: String, submission: GameSubmission) async throws {
        guard isHost else {
            throw GameSyncError.notHost
        }
        
        let data = try encodeToDict(submission)
        try await database.child(FirebasePaths.submission(gameId, playerId)).setValue(data)
        Logger.game("📤 Submitted for \(playerId): \(submission.type)")
    }
    
    func getMyHand() async throws -> [NinjaCard] {
        let handPath = FirebasePaths.playerHand(gameId, playerId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: handPath)
        
        guard let data = snapshot.value as? [[String: Any]] else {
            return []
        }
        
        let jsonData = try JSONSerialization.data(withJSONObject: data)
        return try JSONDecoder().decode([NinjaCard].self, from: jsonData)
    }
    
    func getMyFaction() async throws -> PlayerFaction {
        let factionPath = FirebasePaths.playerFaction(gameId, playerId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: factionPath)
        
        guard let data = snapshot.value as? [String: Any] else {
            throw GameSyncError.dataNotFound
        }
        
        let jsonData = try JSONSerialization.data(withJSONObject: data)
        return try JSONDecoder().decode(PlayerFaction.self, from: jsonData)
    }
    
    /// 讀取任意玩家的流派資料（Host 用於騙徒效果）
    /// - Returns: (factionType, factionNumber, displayText)
    func getPlayerFactionInfo(_ targetId: String) async throws -> (type: Faction, number: Int, displayText: String) {
        // 只有 Host 或自己可以讀取
        guard isHost || targetId == playerId else {
            throw GameSyncError.notHost
        }
        
        let factionPath = FirebasePaths.playerFaction(gameId, targetId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: factionPath)
        
        guard let data = snapshot.value as? [String: Any],
              let typeStr = data["type"] as? String,
              let number = data["number"] as? Int,
              let faction = Faction(rawValue: typeStr) else {
            throw GameSyncError.dataNotFound
        }
        
        let displayText: String
        if faction == .ronin {
            displayText = "浪人"
        } else {
            displayText = "\(faction.displayName) #\(number)"
        }
        
        return (faction, number, displayText)
    }
    
    // MARK: - Log Methods
    
    /// 新增遊戲日誌條目（Host only）
    // MARK: - Game Log Methods (轉發到 FirebaseGameLogService)

    func appendLog(_ entry: GameLogEntry) async throws {
        try await firebaseLogService.appendLog(entry, currentRound: currentState?.round)
    }

    func appendLogs(_ entries: [GameLogEntry]) async throws {
        try await firebaseLogService.appendLogs(entries, currentRound: currentState?.round)
    }

    func getAllLogs() async throws -> [GameLogEntry] {
        try await firebaseLogService.getAllLogs()
    }

    // MARK: - Host Control / Failover

    func updateHostMode(_ isHost: Bool) {
        guard self.isHost != isHost else { return }
        self.isHost = isHost
        discardPileService.updateHostMode(isHost)
        honorTokenService.updateHostMode(isHost)
        firebaseLogService.updateHostMode(isHost)
        Logger.gameImportant("👑 Host mode updated: isHost=\(isHost), player=\(playerId)")
    }

    func ensureHostControlInitialized(initialHostId: String) async throws {
        guard !initialHostId.isEmpty else { return }
        let ref = database.child(FirebasePaths.hostControl(gameId))

        _ = try await runHostControlTransaction(ref: ref) { current in
            let existingHostId = current["activeHostId"] as? String ?? ""
            if !existingHostId.isEmpty {
                return nil
            }

            return [
                "activeHostId": initialHostId,
                "hostEpoch": 1,
                "updatedAt": ServerValue.timestamp()
            ]
        }
    }

    func attemptHostFailover(expectedHostId: String, candidateHostId: String) async throws -> HostControlState? {
        guard !expectedHostId.isEmpty, !candidateHostId.isEmpty else { return nil }
        let ref = database.child(FirebasePaths.hostControl(gameId))

        let state = try await runHostControlTransaction(ref: ref) { current in
            let currentHostId = current["activeHostId"] as? String ?? ""
            guard currentHostId == expectedHostId else {
                return nil
            }

            let currentEpoch = Self.decodeInt(from: current["hostEpoch"], fallback: 1)
            return [
                "activeHostId": candidateHostId,
                "hostEpoch": currentEpoch + 1,
                "updatedAt": ServerValue.timestamp()
            ]
        }

        if let state, state.activeHostId == playerId {
            updateHostMode(true)
        }

        return state
    }
    
    // MARK: - Helpers

    private func runHostControlTransaction(
        ref: DatabaseReference,
        mutation: @escaping ([String: Any]) -> [String: Any]?
    ) async throws -> HostControlState? {
        try await withCheckedThrowingContinuation { continuation in
            ref.runTransactionBlock { currentData in
                let current = currentData.value as? [String: Any] ?? [:]
                guard let updated = mutation(current) else {
                    return TransactionResult.abort()
                }
                currentData.value = updated
                return TransactionResult.success(withValue: currentData)
            } andCompletionBlock: { [weak self] error, committed, snapshot in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                guard committed else {
                    continuation.resume(returning: nil)
                    return
                }

                guard let self,
                      let raw = snapshot?.value as? [String: Any],
                      let state = Self.decodeHostControl(from: raw) else {
                    continuation.resume(returning: nil)
                    return
                }

                Task { @MainActor in
                    self.currentHostControl = state
                    continuation.resume(returning: state)
                }
            }
        }
    }

    private func writeSubmissionNow(_ submission: GameSubmission) async throws {
        let data = try encodeToDict(submission)
        try await database.child(FirebasePaths.submission(gameId, playerId)).setValue(data)
        Logger.game("📤 Submitted: \(submission.type)")
    }

    private func writeSubmissionNowWithTimeout(_ submission: GameSubmission) async throws {
        let timeout = AppConfigStore.shared.submissionWriteTimeoutSeconds

        try await withThrowingTaskGroup(of: Void.self) { [weak self] group in
            guard let self else { return }

            group.addTask {
                try await self.writeSubmissionNow(submission)
            }

            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                throw GameSyncError.submissionWriteTimedOut(timeout)
            }

            do {
                _ = try await group.next()
                group.cancelAll()
            } catch {
                group.cancelAll()
                throw error
            }
        }
    }

    private func shouldQueueSubmission(after error: Error) -> Bool {
        if !isRealtimeConnected { return true }
        if case GameSyncError.submissionWriteTimedOut(_) = error { return true }

        let message = error.localizedDescription.lowercased()
        if message.contains("network") || message.contains("offline") || message.contains("connection") {
            return true
        }

        return false
    }

    private func publishOutboxCount() {
        outboxCountContinuation?.yield(outboxStore.count)
    }

    private func scheduleImmediateOutboxFlush() {
        guard !outboxStore.isEmpty else { return }
        Task { [weak self] in
            guard let self else { return }
            try? await self.flushQueuedSubmissions()
        }
    }

    private func scheduleLogsBackfill() {
        guard logsContinuation != nil else { return }

        logBackfillTask?.cancel()
        logBackfillTask = Task { [weak self] in
            guard let self else { return }
            let backfillLimit = UInt(AppConfigStore.shared.logBackfillLimit)
            do {
                let entries = try await self.fetchRecentLogs(limit: backfillLimit)
                for entry in entries {
                    self.emitLogEntryIfNeeded(entry)
                }
                Logger.network("✅ [Logs] Backfill completed: fetched=\(entries.count)")
            } catch {
                Logger.warning("⚠️ [Logs] Backfill failed: \(error.localizedDescription)")
            }
        }
    }

    private func scheduleOutboxRetry() {
        guard isRealtimeConnected else { return }

        flushRetryTask?.cancel()

        let baseDelay = AppConfigStore.shared.outboxFlushRetryBaseSeconds
        let maxDelay = AppConfigStore.shared.outboxFlushRetryMaxSeconds
        let exponent = min(consecutiveFlushRetryCount, 6)
        let backoffDelay = min(maxDelay, baseDelay * pow(2.0, Double(exponent)))
        let jitterDelay = Double.random(in: 0...(backoffDelay * 0.25))
        let totalDelay = max(0.2, backoffDelay + jitterDelay)
        consecutiveFlushRetryCount += 1

        Logger.network(
            "⏳ [Outbox] Scheduled retry in \(String(format: "%.2f", totalDelay))s (attempt=\(consecutiveFlushRetryCount))"
        )

        flushRetryTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: UInt64(totalDelay * 1_000_000_000))
            guard !Task.isCancelled, self.isRealtimeConnected else { return }
            try? await self.flushQueuedSubmissions()
        }
    }

    private func resetOutboxRetryState() {
        consecutiveFlushRetryCount = 0
        flushRetryTask?.cancel()
        flushRetryTask = nil
    }

    private func emitLogEntryIfNeeded(_ entry: GameLogEntry) {
        guard deliveredLogIds.insert(entry.id).inserted else { return }
        logsContinuation?.yield(entry)
    }

    private func fetchRecentLogs(limit: UInt) async throws -> [GameLogEntry] {
        let query = database
            .child(FirebasePaths.logs(gameId))
            .queryOrdered(byChild: "timestamp")
            .queryLimited(toLast: limit)

        return try await withCheckedThrowingContinuation { continuation in
            query.observeSingleEvent(of: .value) { snapshot in
                guard snapshot.exists() else {
                    continuation.resume(returning: [])
                    return
                }

                var entries: [GameLogEntry] = []
                for child in snapshot.children {
                    guard let childSnapshot = child as? DataSnapshot,
                          let data = childSnapshot.value as? [String: Any] else {
                        continue
                    }

                    do {
                        let jsonData = try JSONSerialization.data(withJSONObject: data)
                        let entry = try JSONDecoder().decode(GameLogEntry.self, from: jsonData)
                        entries.append(entry)
                    } catch {
                        Logger.warning("⚠️ [Logs] Backfill decode skipped: \(error.localizedDescription)")
                    }
                }

                continuation.resume(returning: entries.sorted { $0.timestamp < $1.timestamp })
            } withCancel: { error in
                continuation.resume(throwing: error)
            }
        }
    }
    
    // MARK: - Honor Token Methods
    
    func initializeHonorTokenPool() async throws {
        try await honorTokenService.initializeHonorTokenPool()
    }
    
    func giveHonorTokenToPlayer(_ playerId: String) async throws -> HonorToken? {
        try await honorTokenService.giveHonorTokenToPlayer(playerId)
    }
    
    func getPlayerTokenCount(_ playerId: String) async throws -> Int {
        try await honorTokenService.getPlayerTokenCount(playerId)
    }
    
    func getAllPlayerScores() async throws -> [String: Int] {
        try await honorTokenService.getAllPlayerScores()
    }
    
    /// 轉移榮譽標記（竊賊效果用）
    func transferHonorToken(from sourceId: String, to targetId: String) async throws -> HonorToken? {
        try await honorTokenService.transferHonorToken(from: sourceId, to: targetId)
    }
    
    func getMyTokens() async throws -> [HonorToken] {
        try await honorTokenService.getMyTokens()
    }

    func getMyTotalScore() async throws -> Int {
        try await honorTokenService.getMyTotalScore()
    }
    
    /// 獲取所有玩家的標記數量（公開資訊）
    func getAllPlayerTokenCounts() async throws -> [String: Int] {
        try await honorTokenService.getAllPlayerTokenCounts()
    }
    
    /// 獲取指定玩家的榮譽標記（靈魂商販用）
    func getPlayerHonorTokens(_ playerId: String) async throws -> [HonorToken] {
        try await honorTokenService.getPlayerHonorTokens(playerId)
    }
    
    /// 交換指定的兩個榮譽標記（靈魂商販用）
    func exchangeSpecificTokens(
        myPlayerId: String,
        myTokenId: String,
        theirTokenId: String,
        theirPlayerId: String
    ) async throws {
        try await honorTokenService.exchangeSpecificTokens(
            myPlayerId: myPlayerId,
            myTokenId: myTokenId,
            theirTokenId: theirTokenId,
            theirPlayerId: theirPlayerId
        )
    }
    
    /// 隨機交換榮譽標記（靈魂商販用 - 路線A）
    func exchangeRandomToken(
        myPlayerId: String,
        myTokenId: String,
        theirPlayerId: String
    ) async throws -> HonorToken? {
        try await honorTokenService.exchangeRandomToken(
            myPlayerId: myPlayerId,
            myTokenId: myTokenId,
            theirPlayerId: theirPlayerId
        )
    }
    
    // MARK: - Reveal Phase Methods
    
    func revealAllFactions() async throws {
        guard isHost else { throw GameSyncError.notHost }
        
        Logger.gameImportant("🎭 Revealing all player factions...")
        
        // 1. 讀取所有公開玩家資料
        let publicPlayersPath = FirebasePaths.publicPlayers(gameId)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: publicPlayersPath)
        
        guard let playersData = snapshot.value as? [String: Any] else {
            Logger.error("❌ Failed to read public players data")
            return
        }
        
        try await revealFactions(for: Array(playersData.keys))
        
        Logger.gameImportant("✅ All factions revealed")
    }

    func revealFactions(for playerIds: [String]) async throws {
        guard isHost else { throw GameSyncError.notHost }

        let uniquePlayerIds = Array(Set(playerIds))
        guard !uniquePlayerIds.isEmpty else { return }

        for playerId in uniquePlayerIds {
            let factionPath = FirebasePaths.playerFaction(gameId, playerId)
            let factionSnapshot = try await RealtimeDatabaseAccessor.snapshot(at: factionPath)

            if let factionData = factionSnapshot.value as? [String: Any],
               let factionType = factionData["type"] as? String,
               let factionNumber = factionData["number"] as? Int {
                let playerRef = database.child(FirebasePaths.playerPublic(gameId, playerId))
                try await playerRef.child("isFactionRevealed").setValue(true)
                try await playerRef.child("revealedFaction").setValue(factionType)
                try await playerRef.child("revealedFactionNumber").setValue(factionNumber)
                Logger.game("🎭 Revealed faction for \(playerId): \(factionType)#\(factionNumber)")
            } else {
                Logger.warning("⚠️ [Reveal] Missing faction data for \(playerId), skipped reveal")
            }
        }
    }
    
    /// 揭示單一玩家的陣營（騙徒效果：裁判/竊賊等）
    /// - Returns: 流派顯示文字（如 "蓮花派 #1" 或 "浪人"），如果讀取失敗則返回 nil
    @discardableResult
    func revealPlayerFaction(_ playerId: String) async throws -> String? {
        guard isHost else { throw GameSyncError.notHost }
        
        // 讀取玩家的流派資料
        let factionPath = FirebasePaths.playerFaction(gameId, playerId)
        let factionSnapshot = try await RealtimeDatabaseAccessor.snapshot(at: factionPath)
        
        if let factionData = factionSnapshot.value as? [String: Any],
           let factionType = factionData["type"] as? String,
           let factionNumber = factionData["number"] as? Int {
            
            // 更新該玩家的公開資料
            let playerRef = database.child(FirebasePaths.playerPublic(gameId, playerId))
            try await playerRef.child("isFactionRevealed").setValue(true)
            try await playerRef.child("revealedFaction").setValue(factionType)
            try await playerRef.child("revealedFactionNumber").setValue(factionNumber)
            
            // 生成顯示文字
            let faction = Faction(rawValue: factionType)
            let displayText: String
            if faction == .ronin {
                displayText = "浪人"
            } else if let f = faction {
                displayText = "\(f.displayName) #\(factionNumber)"
            } else {
                displayText = "\(factionType) #\(factionNumber)"
            }
            
            Logger.gameImportant("🎭 [Trickster] Revealed \(playerId)'s faction: \(displayText)")
            return displayText
        } else {
            Logger.error("❌ [Trickster] Failed to read faction data for \(playerId)")
            return nil
        }
    }
    
    // MARK: - Counter Card Methods (反制牌)
    
    /// 設置待處理互動（反制牌等）
    func setPendingInteraction(_ interaction: PendingInteraction?) async throws {
        guard isHost else { throw GameSyncError.notHost }
        
        let stateRef = database.child(FirebasePaths.state(gameId))
        
        if let interaction = interaction {
            let data = try encodeToDict(interaction)
            try await stateRef.child("pendingInteraction").setValue(data)
            Logger.gameImportant("⏳ [Counter] Set pendingInteraction: \(interaction.type.rawValue) → \(interaction.toPlayerId)")
        } else {
            try await stateRef.child("pendingInteraction").removeValue()
            Logger.gameImportant("🧹 [Counter] Cleared pendingInteraction")
        }
    }
    
    /// 更新執行佇列到 Firebase（獨立路徑，不受 updateState 覆蓋）
    func updateExecutionQueue(_ queue: [ExecutionQueueEntry]?) async throws {
        guard isHost else { throw GameSyncError.notHost }

        let ref = database.child(FirebasePaths.executionQueue(gameId))

        if let queue = queue {
            let data = try queue.map { try encodeToDict($0) }
            try await ref.setValue(data)
            Logger.game("📤 ExecutionQueue written: \(queue.count) entries")
        } else {
            try await ref.removeValue()
            Logger.game("📤 ExecutionQueue cleared")
        }
    }

    /// 清除待處理互動（便捷方法）
    func clearPendingInteraction() async throws {
        try await setPendingInteraction(nil)
    }
    
    /// 從玩家手牌移除卡牌（反制牌消耗）
    func removeCardFromPlayerHand(_ playerId: String, cardId: String) async throws {
        guard isHost else { throw GameSyncError.notHost }
        
        let handPath = FirebasePaths.playerHand(gameId, playerId)
        let handRef = database.child(handPath)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: handPath)
        
        guard let handData = snapshot.value as? [[String: Any]] else {
            Logger.warning("⚠️ [Counter] No hand data for \(playerId)")
            return
        }
        
        // 過濾掉要移除的卡牌
        let filteredHand = handData.filter { cardDict in
            guard let id = cardDict["id"] as? String else { return true }
            return id != cardId
        }
        
        // 更新手牌
        try await handRef.setValue(filteredHand)
        
        // 更新公開手牌數量
        let publicRef = database.child(FirebasePaths.playerPublic(gameId, playerId))
        try await publicRef.child("handCount").setValue(filteredHand.count)
        
        Logger.gameImportant("🃏 [Counter] Removed card \(cardId) from \(playerId), remaining: \(filteredHand.count)")
    }
    
    /// 執行擊殺玩家（反制牌結算用）
    func killPlayer(_ playerId: String) async throws {
        guard isHost else { throw GameSyncError.notHost }
        
        // 更新私有資料
        let playerRef = database.child(FirebasePaths.playerData(gameId, playerId))
        try await playerRef.child("isAlive").setValue(false)
        
        // 更新公開資料
        let publicRef = database.child(FirebasePaths.playerPublic(gameId, playerId))
        try await publicRef.child("isAlive").setValue(false)
        
        Logger.gameImportant("💀 [Counter] Player \(playerId) killed")
    }
    
    // MARK: - Helpers
    
    private func encodeToDict<T: Encodable>(_ value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GameSyncError.encodingFailed
        }
        return dict
    }
    
    // MARK: - Card Management (掘墓人用)
    
    /// 將卡牌加入玩家手牌
    func addCardToPlayerHand(_ playerId: String, card: NinjaCard) async throws {
        guard isHost else { throw GameSyncError.notHost }
        
        let handPath = FirebasePaths.playerHand(gameId, playerId)
        let handRef = database.child(handPath)
        let snapshot = try await RealtimeDatabaseAccessor.snapshot(at: handPath)
        
        var existingHand: [[String: Any]] = snapshot.value as? [[String: Any]] ?? []
        let cardData = try encodeToDict(card)
        existingHand.append(cardData)
        
        try await handRef.setValue(existingHand)
        
        // 更新公開手牌數量
        let publicRef = database.child(FirebasePaths.playerPublic(gameId, playerId))
        try await publicRef.child("handCount").setValue(existingHand.count)
        
        Logger.gameImportant("🎴 [CardManagement] Added \(card.type.displayName)#\(card.number) to \(playerId), hand size: \(existingHand.count)")
    }
    
    // MARK: - Discard Pile (棄牌堆)
    
    /// 將卡牌加入棄牌堆
    // MARK: - Discard Pile Methods (轉發到 DiscardPileService)

    func addToDiscardPile(_ cards: [NinjaCard]) async throws {
        try await discardPileService.addToDiscardPile(cards)
    }

    func getDiscardPile() async throws -> [NinjaCard] {
        try await discardPileService.getDiscardPile()
    }

    func removeFromDiscardPile(cardId: UUID) async throws -> NinjaCard? {
        try await discardPileService.removeFromDiscardPile(cardId: cardId)
    }

    func clearDiscardPile() async throws {
        try await discardPileService.clearDiscardPile()
    }
}

// MARK: - Helper Methods

extension FirebaseGameSessionGateway {

    /// 解析 Firebase 標記資料（處理兩種格式）
    /// - Parameter dict: Firebase 字典
    /// - Returns: 解析後的標記陣列
    internal nonisolated static func parseHonorTokens(from dict: [String: Any]) -> [HonorToken] {
        var tokens: [HonorToken] = []

        // 格式 1: [[String: Any]]
        if let tokensArray = dict["honorTokens"] as? [[String: Any]] {
            for tokenData in tokensArray {
                if let data = try? JSONSerialization.data(withJSONObject: tokenData),
                   let token = try? JSONDecoder().decode(HonorToken.self, from: data) {
                    tokens.append(token)
                }
            }
        }
        // 格式 2: [Any] (備用)
        else if let tokensArray = dict["honorTokens"] as? [Any] {
            for tokenData in tokensArray {
                if let tokenDict = tokenData as? [String: Any],
                   let data = try? JSONSerialization.data(withJSONObject: tokenDict),
                   let token = try? JSONDecoder().decode(HonorToken.self, from: data) {
                    tokens.append(token)
                }
            }
        }

        return tokens
    }

    /// Firebase SDK Cache Workaround: 提取正確的玩家資料
    /// - Parameters:
    ///   - rawData: Firebase 返回的原始資料
    ///   - playerId: 目標玩家 ID
    /// - Returns: 正確的玩家資料字典
    internal nonisolated static func extractPlayerData(from rawData: [String: Any], playerId: String) -> [String: Any] {
        // getData() sometimes returns parent node instead of child
        if rawData.keys.contains(playerId) {
            Logger.warning("⚠️ Firebase cache returned parent node, extracting child for player \(playerId)")
            return rawData[playerId] as? [String: Any] ?? rawData
        }
        return rawData
    }

    internal nonisolated static func decodeInt(from raw: Any?, fallback: Int) -> Int {
        if let value = raw as? Int { return value }
        if let value = raw as? Double { return Int(value) }
        if let value = raw as? Int64 { return Int(value) }
        return fallback
    }
}

// MARK: - Errors

enum GameSyncError: Error, LocalizedError {
    case notHost
    case dataNotFound
    case encodingFailed
    case decodingFailed
    case submissionWriteTimedOut(TimeInterval)
    case invalidState(String)

    var errorDescription: String? {
        switch self {
        case .notHost: return "Only host can perform this action"
        case .dataNotFound: return "Data not found"
        case .encodingFailed: return "Failed to encode data"
        case .decodingFailed: return "Failed to decode data"
        case .submissionWriteTimedOut(let timeout): return "Submission write timed out after \(String(format: "%.1f", timeout))s"
        case .invalidState(let details): return "Invalid state: \(details)"
        }
    }
}
