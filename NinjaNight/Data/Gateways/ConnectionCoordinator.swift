//
//  ConnectionCoordinator.swift
//  NinjaNight
//
//  Created by Codex on 2026/2/17.
//

import Foundation
@preconcurrency import FirebaseDatabase

// MARK: - ConnectionCoordinator

/// 遊戲連線協調器
/// 監聽 Realtime Database `/.info/connected`，並在重連時觸發重同步流程。
@MainActor
final class ConnectionCoordinator: ConnectionCoordinating {

    private let database: Database
    private let connectedRef: DatabaseReference
    private var connectedHandle: DatabaseHandle?
    private var reconnectTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var lastWatchdogResetAt: Date?

    private var hasSeenConnectedOnce = false
    private(set) var state: GameConnectionState = .unknown

    private var onStateChange: ConnectionStateChangeHandler?
    private var onReconnect: ConnectionReconnectHandler?

    init(databaseURL: String? = nil) {
        let resolvedURL = databaseURL ?? Constants.Firebase.realtimeDatabaseURL
        database = Database.database(url: resolvedURL)
        connectedRef = database.reference(withPath: ".info/connected")
    }

    func configure(
        onStateChange: ConnectionStateChangeHandler?,
        onReconnect: ConnectionReconnectHandler?
    ) {
        self.onStateChange = onStateChange
        self.onReconnect = onReconnect
    }

    func start() {
        guard connectedHandle == nil else { return }

        connectedHandle = connectedRef.observe(.value) { [weak self] snapshot in
            Task { @MainActor [weak self] in
                self?.handleConnectedSnapshot(snapshot)
            }
        }
        Logger.network("🔌 ConnectionCoordinator started")
    }

    func stop() {
        if let handle = connectedHandle {
            connectedRef.removeObserver(withHandle: handle)
        }
        connectedHandle = nil

        reconnectTask?.cancel()
        reconnectTask = nil
        watchdogTask?.cancel()
        watchdogTask = nil

        hasSeenConnectedOnce = false
        state = .unknown
        lastWatchdogResetAt = nil
        onStateChange = nil
        onReconnect = nil
        Logger.network("🔌 ConnectionCoordinator stopped")
    }

    private func handleConnectedSnapshot(_ snapshot: DataSnapshot) {
        let isConnected = snapshot.value as? Bool ?? false
        if isConnected {
            handleConnected()
        } else {
            handleDisconnected()
        }
    }

    private func handleConnected() {
        watchdogTask?.cancel()
        watchdogTask = nil

        if !hasSeenConnectedOnce {
            hasSeenConnectedOnce = true
            transition(to: .connected)
            return
        }

        if state == .disconnected {
            transition(to: .reconnecting)
            reconnectTask?.cancel()
            reconnectTask = Task { [weak self] in
                guard let self else { return }
                await self.onReconnect?()
                guard !Task.isCancelled else { return }
                self.transition(to: .connected)
            }
            return
        }

        transition(to: .connected)
    }

    private func handleDisconnected() {
        reconnectTask?.cancel()
        reconnectTask = nil
        transition(to: .disconnected)
        startWatchdogIfNeeded()
    }

    private func transition(to newState: GameConnectionState) {
        guard state != newState else { return }
        state = newState
        onStateChange?(newState)
        Logger.network("🔌 Connection state -> \(String(describing: newState))")
    }

    private func startWatchdogIfNeeded() {
        watchdogTask?.cancel()
        watchdogTask = Task { [weak self] in
            guard let self else { return }

            while !Task.isCancelled {
                let threshold = AppConfigStore.shared.reconnectWatchdogThresholdSeconds
                try? await Task.sleep(nanoseconds: UInt64(threshold * 1_000_000_000))
                guard !Task.isCancelled else { return }
                guard self.state == .disconnected else { return }

                let now = Date()
                let cooldown = AppConfigStore.shared.reconnectWatchdogCooldownSeconds
                if let last = self.lastWatchdogResetAt, now.timeIntervalSince(last) < cooldown {
                    continue
                }

                self.lastWatchdogResetAt = now
                Logger.warning("⚠️ [Watchdog] Disconnected too long, forcing RTDB reconnect cycle")
                self.database.goOffline()
                try? await Task.sleep(nanoseconds: 400_000_000)
                self.database.goOnline()
            }
        }
    }
}
