//
//  GameViewModel+Lifecycle.swift
//  NinjaNight
//
//  GameViewModel 的生命週期管理：start / stop / 連線協調 / Host 控制觀察器設置
//

import Foundation

extension GameViewModel {

    // MARK: - Lifecycle

    func start() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let session = preparedSession
            gameSession = session
            try await session.start(
                using: self,
                services: GameSessionStartServices(
                    counterCardService: counterCardService,
                    connectionCoordinator: connectionCoordinator
                )
            )

            Logger.gameImportant("✅ GameViewModel started")
        } catch {
            errorMessage = error.localizedDescription
            Logger.error("❌ Failed to start game: \(error)")
        }
    }

    func stop() {
        gameSession?.stop()
        gameSession = nil
        cancellables.removeAll()
        connectionState = .unknown
        queuedSubmissionCount = 0
        playerPresences = [:]
        activeHostId = nil
        disconnectedTakeoverAlert = nil
        roundParticipationStates.removeAll()
        gameLogService.clear()
        tokenAwardHandler.reset()
        summaryLogger.reset()
        Logger.gameImportant("🛑 GameViewModel stopped")
    }
}
