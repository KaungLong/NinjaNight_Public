//
//  GameStateManager.swift
//  NinjaNight
//
//  純事件匯流排（Event Bus）
//
//  職責：接收 SyncGameState 快照，過濾並向訂閱者發射兩種 Domain 事件：
//    - interactionRequested：有針對本玩家的 pending counterAttack 互動
//    - martyrAwardReceived ：本玩家收到殉道者榮譽標記通知
//
//  注意：狀態儲存與差分計算由 GameStateApplicator 負責；
//        本類不再持有任何 @Published 屬性。
//

import Foundation
import Combine

// MARK: - GameStateManager

/// 純事件匯流排，供 CounterCardService 訂閱 Domain 事件
final class GameStateManager {

    // MARK: - Event Subjects

    /// 有針對本玩家的互動請求（counterAttack 等）
    let interactionRequested = PassthroughSubject<PendingInteraction, Never>()

    /// 本玩家收到殉道者榮譽標記通知
    let martyrAwardReceived = PassthroughSubject<MartyrTokenAward, Never>()

    var interactionRequestedPublisher: AnyPublisher<PendingInteraction, Never> {
        interactionRequested.eraseToAnyPublisher()
    }

    var martyrAwardReceivedPublisher: AnyPublisher<MartyrTokenAward, Never> {
        martyrAwardReceived.eraseToAnyPublisher()
    }

    // MARK: - Private

    private let playerId: String

    // MARK: - Initialization

    init(playerId: String) {
        self.playerId = playerId
    }

    // MARK: - State Processing

    /// 接收新狀態快照，過濾並發射相關事件
    func updateState(_ state: SyncGameState) {
        // 殉道者標記通知（僅本玩家）
        if let award = state.martyrTokenAward, award.playerId == playerId {
            Logger.gameImportant("🙏 [Martyr] Received honor token notification: +\(award.token.value.rawValue) points")
            martyrAwardReceived.send(award)
        }

        // 互動請求（designatedPlayer 路由且目標為本玩家）
        if let interaction = state.pendingInteraction,
           interaction.status == .waiting,
           interaction.type.routingTarget == .designatedPlayer,
           interaction.toPlayerId == playerId {
            Logger.gameImportant("🔔 Interaction request received: \(interaction.type)")
            interactionRequested.send(interaction)
        }
    }
}
