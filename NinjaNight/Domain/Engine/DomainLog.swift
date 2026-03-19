//
//  DomainLog.swift
//  NinjaNight
//
//  Pure Foundation logging for Domain layer.
//  No Firebase/Crashlytics dependency — safe to use inside NinjaNightDomain package.
//

import Foundation
import os.log

// MARK: - DomainLog

nonisolated enum DomainLog {

    private static let subsystem = "com.example.NinjaNight.Domain"

    private static let gameLogger   = os.Logger(subsystem: subsystem, category: "Game")
    private static let generalLogger = os.Logger(subsystem: subsystem, category: "General")

    nonisolated(unsafe) static var isVerboseEnabled = false

    // MARK: - Interface (mirrors Logger convenience methods)

    static func game(_ message: String) {
        guard isVerboseEnabled else { return }
        gameLogger.info("\(message, privacy: .public)")
    }

    static func gameImportant(_ message: String) {
        gameLogger.info("\(message, privacy: .public)")
    }

    static func warning(_ message: String) {
        generalLogger.warning("\(message, privacy: .public)")
    }

    static func error(_ message: String) {
        generalLogger.error("\(message, privacy: .public)")
    }
}
