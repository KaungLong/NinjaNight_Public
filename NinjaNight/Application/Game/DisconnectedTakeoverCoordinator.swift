//
//  DisconnectedTakeoverCoordinator.swift
//  NinjaNight
//

import Foundation

// MARK: - DisconnectedTakeoverAlert

struct DisconnectedTakeoverAlert: Identifiable, Equatable {
    let playerId: String
    let displayName: String
    var id: String { playerId }
}

// MARK: - DisconnectedTakeoverCoordinator

/// 管理斷線接管的本地狀態與決策
/// - 擁有 temporarilyMockControlledPlayerIds / dismissedTakeoverPromptPlayerIds
/// - 純同步邏輯，async Firebase 副作用由 VM 執行
@MainActor
final class DisconnectedTakeoverCoordinator {

    // MARK: Owned State

    /// 已切換為暫時 Mock 控制的玩家 ID
    private(set) var temporarilyMockControlledPlayerIds: Set<String> = []

    /// 暫時忽略接管提示的玩家 ID（直到重新連線）
    private(set) var dismissedTakeoverPromptPlayerIds: Set<String> = []

    private let mockPlayerCoordinator: MockPlayerCoordinator

    init(mockPlayerCoordinator: MockPlayerCoordinator) {
        self.mockPlayerCoordinator = mockPlayerCoordinator
    }

    // MARK: - Postpone Prompt

    /// 暫緩接管提示，回傳被暫緩的玩家 ID（供 VM 清除彈窗）
    func postponePrompt(currentAlert: DisconnectedTakeoverAlert?) -> String? {
        guard let alert = currentAlert else { return nil }
        dismissedTakeoverPromptPlayerIds.insert(alert.playerId)
        return alert.playerId
    }

    // MARK: - Confirm Takeover

    struct ConfirmTakeoverResult {
        let targetId: String
        let newParticipationState: RoundParticipationState
    }

    /// 確認接管：更新集合、啟用 Mock 玩家，回傳需套用的參與狀態
    func confirmTakeover(targetId: String) -> ConfirmTakeoverResult {
        temporarilyMockControlledPlayerIds.insert(targetId)
        dismissedTakeoverPromptPlayerIds.remove(targetId)
        mockPlayerCoordinator.enableTemporaryMockPlayer(targetId)
        Logger.gameImportant("🤖 [Takeover] Host switched \(targetId) to temporary mock mode")

        let state = RoundParticipationState(
            mode: .mockControlled,
            isolationRoundsRemaining: AppConfigStore.shared.isolationRoundsAfterTakeover
        )
        return ConfirmTakeoverResult(targetId: targetId, newParticipationState: state)
    }

    // MARK: - Apply TakeoverEvaluation

    enum AlertUpdate {
        case noChange
        case clear
        case show(DisconnectedTakeoverAlert)
    }

    struct EvaluationApplication {
        var isolatedToSpectating: [(playerId: String, newState: RoundParticipationState)] = []
        var alertUpdate: AlertUpdate = .noChange
    }

    /// 套用 PresenceEventHandler 的評估結果，回傳 VM 需執行的副作用
    func applyEvaluation(
        _ eval: TakeoverEvaluation,
        currentParticipationStates: [String: RoundParticipationState]
    ) -> EvaluationApplication {
        // 重連玩家：從 dismissed set 移除
        for pid in eval.reconnectedPlayers {
            dismissedTakeoverPromptPlayerIds.remove(pid)
        }

        var result = EvaluationApplication()

        // 隔離中重連：計算新的觀戰參與狀態
        for pid in eval.isolatedPlayersToSpectating {
            let newState = RoundParticipationState(
                mode: .spectating,
                isolationRoundsRemaining: max(1, currentParticipationStates[pid]?.isolationRoundsRemaining ?? 1)
            )
            result.isolatedToSpectating.append((playerId: pid, newState: newState))
        }

        // 彈窗決策
        if eval.clearCurrentAlert {
            result.alertUpdate = .clear
        } else if let alertInfo = eval.showAlert {
            result.alertUpdate = .show(
                DisconnectedTakeoverAlert(playerId: alertInfo.playerId, displayName: alertInfo.displayName)
            )
        }

        return result
    }

    // MARK: - Sync Mock Automation

    /// 根據 roundParticipationStates 同步 temporarilyMockControlledPlayerIds 與 mockPlayerCoordinator
    func syncMockAutomation(with participationStates: [String: RoundParticipationState]) {
        let shouldAutomate = Set(
            participationStates.compactMap { (id, state) -> String? in
                state.mode == .mockControlled ? id : nil
            }
        )

        for pid in shouldAutomate.subtracting(temporarilyMockControlledPlayerIds) {
            temporarilyMockControlledPlayerIds.insert(pid)
            mockPlayerCoordinator.enableTemporaryMockPlayer(pid)
        }

        for pid in temporarilyMockControlledPlayerIds.subtracting(shouldAutomate) {
            temporarilyMockControlledPlayerIds.remove(pid)
            mockPlayerCoordinator.disableTemporaryMockPlayer(pid)
        }
    }

    // MARK: - Reset

    func reset() {
        temporarilyMockControlledPlayerIds.removeAll()
        dismissedTakeoverPromptPlayerIds.removeAll()
    }
}
