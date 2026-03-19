//
//  ExecutionQueuePolicy.swift
//  NinjaNight
//
//  執行佇列純邏輯策略（從 ActionExecutionManager 提取，可單元測試）
//
//  TDD：本檔案由 JoninPhaseTests 驅動建立
//  Red stub → 待 Green 實作填入正確邏輯
//

import Foundation

nonisolated enum ExecutionQueuePolicy {

    /// 依卡牌編號由小到大排序執行佇列
    /// Gherkin: jonin_phase.feature — "上忍編號決定執行順序"
    static func sortedByCardNumber(
        _ entries: [(playerId: String, card: NinjaCard)]
    ) -> [(playerId: String, card: NinjaCard)] {
        entries.sorted { $0.card.number < $1.card.number }
    }

    /// 判斷玩家是否應跳過執行（已死亡）
    /// Gherkin: jonin_phase.feature — "已死亡的上忍持有者跳過執行"
    static func shouldSkipExecution(player: Player?) -> Bool {
        guard let player else { return false }
        return !player.isAlive
    }
}
