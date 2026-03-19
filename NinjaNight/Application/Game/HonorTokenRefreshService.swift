//
//  HonorTokenRefreshService.swift
//  NinjaNight
//

import Foundation

// MARK: - HonorTokenRefreshService

/// 封裝榮譽標記資料刷新邏輯，從 Firebase 讀取並回傳結果供 VM 套用
@MainActor
final class HonorTokenRefreshService {

    // MARK: - Refresh Methods

    /// 刷新我的榮譽標記列表
    /// - Returns: 取得的標記陣列；失敗時為 nil
    func refreshMyTokens(syncService: any GameSessionGateway) async -> [HonorToken]? {
        do {
            let tokens = try await syncService.getMyTokens()
            Logger.game("\(GameEmoji.honorToken) Refreshed my tokens: \(tokens.count) tokens")
            return tokens
        } catch {
            Logger.error("❌ Failed to refresh my tokens: \(error)")
            return nil
        }
    }

    /// 刷新所有玩家的榮譽標記數量
    /// - Returns: 各玩家 ID 對應標記數量；失敗時為 nil
    func refreshPlayerTokenCounts(syncService: any GameSessionGateway) async -> [String: Int]? {
        do {
            let counts = try await syncService.getAllPlayerTokenCounts()
            Logger.game("\(GameEmoji.honorToken) Refreshed all player token counts")
            return counts
        } catch {
            Logger.error("❌ Failed to refresh player token counts: \(error)")
            return nil
        }
    }

    // MARK: - Combined Refresh

    struct RefreshAllResult {
        var myTokens: [HonorToken]?
        var playerTokenCounts: [String: Int]?
    }

    /// 同時刷新我的標記與所有玩家標記數量
    func refreshAllTokenData(syncService: any GameSessionGateway) async -> RefreshAllResult {
        async let tokens = refreshMyTokens(syncService: syncService)
        async let counts = refreshPlayerTokenCounts(syncService: syncService)
        return RefreshAllResult(myTokens: await tokens, playerTokenCounts: await counts)
    }
}
