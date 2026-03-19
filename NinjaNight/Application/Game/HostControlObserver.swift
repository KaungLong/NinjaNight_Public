//
//  HostControlObserver.swift
//  NinjaNight
//

import Foundation

// MARK: - HostControlObserver

/// 訂閱 hostControlStream，計算 Host 角色變化，並透過 callback 通知 VM 執行副作用
@MainActor
final class HostControlObserver {

    typealias HostChangedHandler  = @MainActor @Sendable (String) -> Void
    typealias BecameHostHandler   = @MainActor @Sendable () async -> Void
    typealias LostHostHandler     = @MainActor @Sendable () -> Void

    // MARK: Internal state

    private var streamTask: Task<Void, Never>?
    private var activeHostId: String?
    private var currentIsHost: Bool = false
    private var localPlayerId: String = ""

    // MARK: Callbacks

    private var onHostChanged: HostChangedHandler?
    private var onBecameHost: BecameHostHandler?
    private var onLostHost: LostHostHandler?

    // MARK: Configure / Start / Stop

    func configure(
        localPlayerId: String,
        initialIsHost: Bool,
        onHostChanged: HostChangedHandler?,
        onBecameHost: BecameHostHandler?,
        onLostHost: LostHostHandler?
    ) {
        self.localPlayerId = localPlayerId
        self.currentIsHost = initialIsHost
        self.onHostChanged = onHostChanged
        self.onBecameHost = onBecameHost
        self.onLostHost = onLostHost
    }

    /// 外部（如 attemptHostFailover）需要直接套用 HostControlState 時呼叫
    func apply(_ hostControl: HostControlState) {
        applyHostControl(hostControl)
    }

    func start(syncService: any GameSessionGateway) {
        guard streamTask == nil else { return }
        streamTask = Task {
            for await hostControl in syncService.hostControlStream {
                await MainActor.run {
                    self.applyHostControl(hostControl)
                }
            }
        }
    }

    func stop() {
        streamTask?.cancel()
        streamTask = nil
        activeHostId = nil
        currentIsHost = false
        onHostChanged = nil
        onBecameHost = nil
        onLostHost = nil
    }

    // MARK: Private

    private func applyHostControl(_ hostControl: HostControlState) {
        let previousHostId = activeHostId
        activeHostId = hostControl.activeHostId

        // 通知 VM 更新 activeHostId 與玩家 isHost 旗標
        onHostChanged?(hostControl.activeHostId)

        // 計算角色是否變化
        let shouldBeHost = (hostControl.activeHostId == localPlayerId)
        if shouldBeHost != currentIsHost {
            currentIsHost = shouldBeHost
            if shouldBeHost {
                let handler = onBecameHost
                Task { @MainActor in
                    await handler?()
                }
            } else {
                onLostHost?()
            }
        }

        guard previousHostId != hostControl.activeHostId else { return }
        Logger.gameImportant("👑 [HostControl] Active host changed: \(previousHostId ?? "nil") -> \(hostControl.activeHostId) (epoch \(hostControl.hostEpoch))")
    }
}
