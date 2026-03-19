//
//  ConnectionCoordinating.swift
//  NinjaNight
//

import Foundation

// MARK: - GameConnectionState

enum GameConnectionState: Equatable, Sendable {
    case unknown
    case connected
    case disconnected
    case reconnecting
}

// MARK: - Connection Coordinator Ports

typealias ConnectionStateChangeHandler = @MainActor @Sendable (GameConnectionState) -> Void
typealias ConnectionReconnectHandler = @MainActor @Sendable () async -> Void

@MainActor
protocol ConnectionCoordinating: AnyObject {
    func configure(
        onStateChange: ConnectionStateChangeHandler?,
        onReconnect: ConnectionReconnectHandler?
    )
    func start()
    func stop()
}
