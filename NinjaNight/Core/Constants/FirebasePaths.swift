//
//  FirebasePaths.swift
//  NinjaNight
//
//  Firebase Realtime Database 路徑常量
//

import Foundation

/// Firebase 路徑常量
nonisolated enum FirebasePaths {
    
    /// 遊戲根路徑
    static func game(_ gameId: String) -> String {
        "games/\(gameId)"
    }
    
    /// 遊戲狀態路徑
    static func state(_ gameId: String) -> String {
        "games/\(gameId)/state"
    }
    
    /// 遊戲進度路徑
    static func progress(_ gameId: String) -> String {
        "games/\(gameId)/progress"
    }
    
    /// 玩家私有數據路徑
    static func playerData(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/players/\(playerId)"
    }
    
    /// 玩家手牌路徑
    static func playerHand(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/players/\(playerId)/hand"
    }
    
    /// 玩家陣營路徑
    static func playerFaction(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/players/\(playerId)/faction"
    }
    
    /// 玩家存活狀態路徑
    static func playerAlive(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/players/\(playerId)/isAlive"
    }
    
    /// 玩家提交路徑
    static func submission(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/submissions/\(playerId)"
    }
    
    /// 所有提交路徑
    static func allSubmissions(_ gameId: String) -> String {
        "games/\(gameId)/submissions"
    }
    
    /// 公開玩家資訊路徑
    static func publicPlayers(_ gameId: String) -> String {
        "games/\(gameId)/publicPlayers"
    }
    
    /// 單個玩家公開資訊路徑
    static func playerPublic(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/publicPlayers/\(playerId)"
    }
    
    /// 遊戲日誌路徑
    static func logs(_ gameId: String) -> String {
        "games/\(gameId)/logs"
    }

    /// 遊戲聊天室訊息路徑
    static func chatMessages(_ gameId: String) -> String {
        "games/\(gameId)/chat/messages"
    }
    
    /// 單條日誌路徑
    static func log(_ gameId: String, _ logId: String) -> String {
        "games/\(gameId)/logs/\(logId)"
    }
    
    /// 輪抽保留牌路徑
    static func keptCards(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/keptCards/\(playerId)"
    }
    
    // MARK: - 榮譽標記路徑
    
    /// 榮譽標記池路徑
    static func honorTokenPool(_ gameId: String) -> String {
        "games/\(gameId)/honorTokenPool"
    }
    
    /// 棄牌堆路徑
    static func discardPile(_ gameId: String) -> String {
        "games/\(gameId)/discardPile"
    }

    /// 執行佇列路徑（Host-only，獨立於 state 避免被 updateState 覆蓋）
    static func executionQueue(_ gameId: String) -> String {
        "games/\(gameId)/executionQueue"
    }

    /// 玩家連線 presence 根路徑
    static func presenceRoot(_ gameId: String) -> String {
        "games/\(gameId)/presence"
    }

    /// 單個玩家 presence 路徑
    static func presence(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/presence/\(playerId)"
    }

    /// Host 接班控制狀態
    static func hostControl(_ gameId: String) -> String {
        "games/\(gameId)/hostControl"
    }
    
    // MARK: - 已棄用路徑（資料正規化後不再使用）
    // 榮譽標記資料現在統一儲存在 publicPlayers/{playerId}/honorTokens
    
    /// @deprecated 使用 publicPlayers/{playerId}/honorTokens 代替
    static func playerTokens(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/playerTokens/\(playerId)/tokens"
    }
    
    /// @deprecated 使用 publicPlayers/{playerId}/honorTokens.count 代替
    static func playerTokenCount(_ gameId: String, _ playerId: String) -> String {
        "games/\(gameId)/playerTokens/\(playerId)/count"
    }
    
    /// @deprecated 使用 publicPlayers 代替
    static func allPlayerTokens(_ gameId: String) -> String {
        "games/\(gameId)/playerTokens"
    }
}
