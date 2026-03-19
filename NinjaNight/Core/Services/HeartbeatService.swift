//
//  HeartbeatService.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import Foundation
import Combine

// MARK: - HeartbeatService

/// 玩家心跳服務
/// 定期發送心跳更新 lastSeen 時間戳，讓其他玩家知道連線狀態
@MainActor
final class HeartbeatService: ObservableObject {
    
    // MARK: - Properties
    
    private let firestoreService: FirestoreService
    private var timer: Timer?
    private var roomId: String?
    private var playerId: String?
    private var isActive = false
    private var heartbeatInterval: TimeInterval { AppConfigStore.shared.heartbeatInterval }
    
    // MARK: - Initialization
    
    init(firestoreService: FirestoreService) {
        self.firestoreService = firestoreService
        Logger.network("HeartbeatService initialized")
    }
    
    // MARK: - Public Methods
    
    /// 開始發送心跳
    func start(roomId: String, playerId: String) {
        guard !isActive else { return }
        
        self.roomId = roomId
        self.playerId = playerId
        self.isActive = true
        
        // 立即發送一次心跳
        Task {
            await sendHeartbeat()
        }
        
        // 設定定時器
        timer = Timer.scheduledTimer(withTimeInterval: heartbeatInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.sendHeartbeat()
            }
        }
        
        Logger.network("Heartbeat started for player \(playerId) in room \(roomId), interval=\(heartbeatInterval)s")
    }
    
    /// 停止發送心跳
    func stop() {
        timer?.invalidate()
        timer = nil
        isActive = false
        roomId = nil
        playerId = nil
        Logger.network("Heartbeat stopped")
    }
    
    // MARK: - Private Methods
    
    private func sendHeartbeat() async {
        guard let roomId = roomId, let playerId = playerId else { return }
        
        do {
            try await firestoreService.updateHeartbeat(roomId: roomId, playerId: playerId)
        } catch {
            // 心跳失敗不需要特別處理，可能是網路問題或已離開房間
            Logger.warning("Heartbeat failed: \(error.localizedDescription)")
        }
    }
}
