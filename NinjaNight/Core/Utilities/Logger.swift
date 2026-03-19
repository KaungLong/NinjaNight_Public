//
//  Logger.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation
import os.log
import FirebaseCrashlytics

// MARK: - Logger

/// 統一日誌系統
/// 使用 Apple 的 os.log 框架
nonisolated enum Logger {
    
    // MARK: - Subsystems
    
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.example.NinjaNight"
    
    // MARK: - Categories
    
    private static let authLogger = os.Logger(subsystem: subsystem, category: "Auth")
    private static let gameLogger = os.Logger(subsystem: subsystem, category: "Game")
    private static let networkLogger = os.Logger(subsystem: subsystem, category: "Network")
    private static let databaseLogger = os.Logger(subsystem: subsystem, category: "Database")
    private static let uiLogger = os.Logger(subsystem: subsystem, category: "UI")
    private static let generalLogger = os.Logger(subsystem: subsystem, category: "General")
    
    // MARK: - Configuration
    
    /// 是否啟用詳細日誌（設為 false 可大幅減少輸出）
    nonisolated(unsafe) static var isVerboseEnabled = false
    
    /// 啟用日誌的遊戲階段（nil = 全部啟用，空陣列 = 全部禁用）
    nonisolated(unsafe) static var enabledPhases: Set<String>? = nil
    
    // MARK: - Log Categories
    
    enum Category {
        case auth
        case game
        case network
        case database
        case ui
        case general
        
        var logger: os.Logger {
            switch self {
            case .auth: return authLogger
            case .game: return gameLogger
            case .network: return networkLogger
            case .database: return databaseLogger
            case .ui: return uiLogger
            case .general: return generalLogger
            }
        }
    }
    
    // MARK: - Logging Methods
    
    /// Debug 級別日誌
    static func debug(_ message: String, category: Category = .general) {
        category.logger.debug("🔍 \(message)")
    }
    
    /// Info 級別日誌
    static func info(_ message: String, category: Category = .general) {
        category.logger.info("ℹ️ \(message)")
    }
    
    /// Warning 級別日誌
    static func warning(_ message: String, category: Category = .general) {
        category.logger.warning("⚠️ \(message)")
    }
    
    /// Error 級別日誌
    static func error(_ message: String, category: Category = .general) {
        category.logger.error("❌ \(message)")
        Crashlytics.crashlytics().log("❌ [\(category)] \(message)")
    }
    
    /// Error 級別日誌（帶 Error 物件）
    static func error(_ error: Error, message: String? = nil, category: Category = .general) {
        let errorMessage = message ?? "Error occurred"
        category.logger.error("❌ \(errorMessage): \(error.localizedDescription)")
        Crashlytics.crashlytics().record(error: error)
    }
    
    /// Critical 級別日誌
    static func critical(_ message: String, category: Category = .general) {
        category.logger.critical("🚨 \(message)")
        Crashlytics.crashlytics().log("🚨 CRITICAL: [\(category)] \(message)")
    }
}

// MARK: - Convenience Extensions

nonisolated extension Logger {
    
    /// 記錄認證事件
    static func auth(_ message: String) {
        info(message, category: .auth)
    }
    
    /// 記錄遊戲事件（受 isVerboseEnabled 控制）
    static func game(_ message: String) {
        guard isVerboseEnabled else { return }
        info(message, category: .game)
    }
    
    /// 記錄特定遊戲階段事件（受 enabledPhases 控制）
    static func gamePhase(_ phase: String, _ message: String) {
        // 如果 enabledPhases 為 nil，則全部允許
        // 如果有設定，則只允許指定的階段
        if let enabled = enabledPhases {
            guard enabled.contains(phase) else { return }
        } else if !isVerboseEnabled {
            return
        }
        info("[\(phase)] \(message)", category: .game)
    }
    
    /// 記錄重要遊戲事件（始終輸出，用於關鍵日誌）
    static func gameImportant(_ message: String) {
        info(message, category: .game)
    }
    
    /// 記錄網路事件
    static func network(_ message: String) {
        debug(message, category: .network)
    }
    
    /// 記錄資料庫事件
    static func database(_ message: String) {
        debug(message, category: .database)
    }
    
    /// 記錄 UI 事件
    static func ui(_ message: String) {
        debug(message, category: .ui)
    }
}

// MARK: - Performance Logging

nonisolated extension Logger {
    
    /// 測量並記錄執行時間
    static func measure<T>(
        _ operation: String,
        category: Category = .general,
        block: () throws -> T
    ) rethrows -> T {
        let start = CFAbsoluteTimeGetCurrent()
        let result = try block()
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        debug("⏱ \(operation) took \(String(format: "%.3f", elapsed))s", category: category)
        return result
    }
    
    /// 測量並記錄異步執行時間
    static func measureAsync<T>(
        _ operation: String,
        category: Category = .general,
        block: () async throws -> T
    ) async rethrows -> T {
        let start = CFAbsoluteTimeGetCurrent()
        let result = try await block()
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        debug("⏱ \(operation) took \(String(format: "%.3f", elapsed))s", category: category)
        return result
    }
}
