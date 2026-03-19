//
//  GamePresentationPorts.swift
//  NinjaNight
//

import Foundation
import Combine

// MARK: - CounterCardEventListening

@MainActor
protocol CounterCardEventListening: AnyObject {
    func subscribe(
        interactionRequested: AnyPublisher<PendingInteraction, Never>,
        martyrAwardReceived: AnyPublisher<MartyrTokenAward, Never>
    )
}

@MainActor
protocol CounterCardSyncConfiguring: CounterCardEventListening {
    func configure(syncService: any GameSessionGateway)
}

// MARK: - GameLogWriting

@MainActor
protocol GameLogWriting: AnyObject {
    func append(_ entry: GameLogEntry)
}
