//
//  Constants.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation

// MARK: - Constants

/// 全域常數
nonisolated enum Constants {
    
    // MARK: - App Info
    
    nonisolated enum App {
        static let name = "NinjaNight"
        static let bundleId = "com.example.NinjaNight"
        static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        static let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }
    
    // MARK: - Game Rules
    
    nonisolated enum Game {
        /// 最少玩家數
        static let minPlayers = 4
        
        /// 最多玩家數
        static let maxPlayers = 11
        
        /// 玩家初始榮譽點數
        static let initialHonorPoints = 0
        
        /// 獲勝陣營榮譽點數
        static let winHonorPoints = 3
        
        /// 存活獎勵榮譽點數
        static let surviveHonorPoints = 1
        
        /// 浪人存活榮譽點數
        static let roninSurviveHonorPoints = 5
        
        /// 每人發牌數（輪抽前）
        static let cardsPerPlayerForDraft = 3
        
        /// 最終保留手牌數
        static let finalHandSize = 2
        
        /// 行動子階段數
        static let actionSubPhaseCount = 5
    }
    
    // MARK: - Room
    
    nonisolated enum Room {
        /// 房間碼長度
        static let codeLength = 4
        
        /// 房間碼字元集
        static let codeCharacters = "0123456789"
        
        /// 預設最大玩家數
        static let defaultMaxPlayers = 8
        
        /// 房間過期時間（秒）
        static let expirationTime: TimeInterval = 3600 // 1 小時
    }
    
    // MARK: - Timing

    nonisolated enum Timing {
        /// 準備倒數（秒）
        static let readyCountdown = 3

        /// 輪抽選擇時間（秒）
        static let draftTime = 30

        /// 行動選擇時間（秒）
        static let actionTime = 45

        /// 階段轉換延遲（秒）
        static let phaseTransitionDelay: Double = 1.5

        /// 結算顯示時間（秒）
        static let resultDisplayTime: Double = 2.0

        /// 自動跳過延遲（秒）- 無需行動時自動跳到下一階段
        static let autoSkipDelay: Double = 1.5

        /// 行動結果顯示時間（秒）
        static let actionResultDisplayTime: Double = 2.0

        /// 子階段切換動畫時間（秒）
        static let subPhaseTransitionTime: Double = 0.5
    }
    
    // MARK: - Animation
    
    nonisolated enum Animation {
        /// 卡牌翻轉時間
        static let cardFlipDuration: Double = 0.6
        
        /// 卡牌移動時間
        static let cardMoveDuration: Double = 0.3
        
        /// 淡入淡出時間
        static let fadeDuration: Double = 0.25
        
        /// 彈跳動畫響應時間
        static let springResponse: Double = 0.4
        
        /// 彈跳動畫阻尼
        static let springDamping: Double = 0.75
    }
    
    // MARK: - Firebase
    
    nonisolated enum Firebase {
        /// Realtime Database 連線 URL（公開版為佔位值，請在本機替換）
        static let realtimeDatabaseURL = "https://your-firebase-project-id-default-rtdb.region.firebasedatabase.app"

        /// Firestore 集合名稱
        nonisolated enum Collections {
            static let users = "users"
            static let rooms = "rooms"
            static let players = "players"
        }
        
        /// Realtime Database 路徑
        nonisolated enum Paths {
            static let games = "games"
            static let players = "players"
            static let actions = "actions"
        }
    }
    
    // MARK: - UserDefaults Keys
    
    nonisolated enum UserDefaultsKeys {
        static let userId = "userId"
        static let displayName = "displayName"
        static let lastRoomId = "lastRoomId"
        static let soundEnabled = "soundEnabled"
        static let hapticEnabled = "hapticEnabled"
    }
}
