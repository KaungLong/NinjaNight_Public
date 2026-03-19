//
//  GameViewModelServices.swift
//  NinjaNight
//

import Foundation

// MARK: - GameViewModelServices

/// Presentation/Data helper services owned by GameViewModel but built in the composition root.
@MainActor
struct GameViewModelServices {
    let gameLogService: GameLogService
    let counterCardService: CounterCardService
    let connectionCoordinator: any ConnectionCoordinating
}
