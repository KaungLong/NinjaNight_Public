//
//  RoundParticipationPolicy.swift
//  NinjaNight
//
//  回合參與狀態轉換策略（純邏輯，可單元測試）
//

import Foundation

nonisolated enum RoundParticipationPolicy {

    static func normalize(
        _ map: [String: RoundParticipationState],
        allPlayerIds: [String]
    ) -> [String: RoundParticipationState] {
        var result = map
        for id in allPlayerIds where result[id] == nil {
            result[id] = RoundParticipationState(mode: .active, isolationRoundsRemaining: 0)
        }
        return result
    }

    static func nextRoundState(from previous: RoundParticipationState) -> RoundParticipationState {
        switch previous.mode {
        case .active:
            return previous
        case .mockControlled:
            let rounds = max(0, previous.isolationRoundsRemaining)
            if rounds > 0 {
                return RoundParticipationState(mode: .isolatedThisRound, isolationRoundsRemaining: rounds)
            }
            return RoundParticipationState(mode: .active, isolationRoundsRemaining: 0)
        case .isolatedThisRound, .spectating:
            if previous.isolationRoundsRemaining > 1 {
                return RoundParticipationState(
                    mode: previous.mode,
                    isolationRoundsRemaining: previous.isolationRoundsRemaining - 1
                )
            }
            return RoundParticipationState(mode: .rejoinNextRound, isolationRoundsRemaining: 0)
        case .rejoinNextRound:
            return RoundParticipationState(mode: .active, isolationRoundsRemaining: 0)
        }
    }

    static func buildNextRoundMap(
        from current: [String: RoundParticipationState],
        allPlayerIds: [String]
    ) -> [String: RoundParticipationState] {
        var result = normalize(current, allPlayerIds: allPlayerIds)
        for id in allPlayerIds {
            let previous = result[id] ?? RoundParticipationState(mode: .active, isolationRoundsRemaining: 0)
            result[id] = nextRoundState(from: previous)
        }
        return result
    }

    static func isRoundParticipant(mode: RoundParticipationMode) -> Bool {
        switch mode {
        case .active, .mockControlled, .rejoinNextRound:
            return true
        case .isolatedThisRound, .spectating:
            return false
        }
    }

    /// 回合參與狀態橫幅文字（觀戰/隔離/接管 時顯示；active 時回傳 nil）
    static func statusBannerText(for mode: RoundParticipationMode) -> String? {
        switch mode {
        case .mockControlled:
            return "你目前由系統暫時接管，本回合為觀戰狀態"
        case .isolatedThisRound:
            return "你本回合處於隔離狀態，請先觀戰"
        case .spectating:
            return "你目前為觀戰狀態，回合結束後可恢復參與"
        case .rejoinNextRound:
            return "你將於下一回合恢復參與，暫時觀戰中"
        case .active:
            return nil
        }
    }

    static func isObserverOnly(mode: RoundParticipationMode, isMockPlayerId: Bool) -> Bool {
        switch mode {
        case .active:
            return false
        case .mockControlled:
            return !isMockPlayerId
        case .isolatedThisRound, .spectating:
            return true
        case .rejoinNextRound:
            return false
        }
    }
}
