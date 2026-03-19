//
//  PlayerPublicDataSync.swift
//  NinjaNight
//

import Foundation

/// 從 publicPlayers 快照同步本地玩家模型的純轉換邏輯
enum PlayerPublicDataSync {
    struct Result {
        var players: [Player]
        var myTokens: [HonorToken]
    }

    /// 根據 Firebase publicPlayers 快照，更新 players 陣列與本地榮譽標記
    static func sync(
        players: [Player],
        from publicPlayers: [String: PublicPlayerData],
        localPlayerId: String
    ) -> Result {
        var updated = players
        var myTokens: [HonorToken] = []

        for i in 0..<updated.count {
            guard let publicData = publicPlayers[updated[i].id] else { continue }

            // 同步 isAlive / status
            if updated[i].isAlive != publicData.isAlive {
                updated[i].isAlive = publicData.isAlive
                if !publicData.isAlive {
                    updated[i].status = .dead
                } else if updated[i].status == .dead {
                    updated[i].status = .waiting
                }
            }

            // 同步 factionCard（第二輪會重新分配，需覆蓋舊值）
            if publicData.isFactionRevealed,
               let factionStr = publicData.revealedFaction,
               let faction = Faction(rawValue: factionStr),
               let number = publicData.revealedFactionNumber {
                let current = updated[i].factionCard
                if current?.faction != faction || current?.number != number {
                    updated[i].factionCard = FactionCard(faction: faction, number: number)
                }
            } else if !publicData.isFactionRevealed && updated[i].id != localPlayerId {
                updated[i].factionCard = nil
            }

            // 同步榮譽標記分數
            updated[i].honorPoints = publicData.honorScore

            // 收集自己的榮譽標記陣列
            if updated[i].id == localPlayerId {
                let oldCount = myTokens.count
                myTokens = publicData.honorTokens
                if oldCount != publicData.honorTokens.count {
                    Logger.gameImportant("🎴 [PlayerPublicDataSync] myTokens updated: \(oldCount) -> \(publicData.honorTokens.count)")
                }
            }
        }

        // Debug: token 狀態一致性檢查
        if let myPublicData = publicPlayers[localPlayerId],
           myPublicData.honorTokenCount != myTokens.count {
            Logger.warning("⚠️ [PlayerPublicDataSync] Token mismatch! publicData: \(myPublicData.honorTokenCount), myTokens: \(myTokens.count)")
        }

        return Result(players: updated, myTokens: myTokens)
    }
}
