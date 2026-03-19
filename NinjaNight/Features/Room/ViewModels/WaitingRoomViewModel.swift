//
//  WaitingRoomViewModel.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Combine

// MARK: - WaitingRoomViewModel

/// 等待室 ViewModel
@MainActor
final class WaitingRoomViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var isReady = false
    @Published var isLoading = false
    @Published var isStartingGame = false
    @Published var error: String?
    @Published private(set) var room: Room?
    @Published private(set) var players: [Player] = []
    @Published var showKickedAlert = false
    @Published var showRoomDeletedAlert = false
    @Published var startedGameId: String?
    
    // MARK: - Dependencies
    
    private let observeRoomUseCase: ObserveRoomUseCase
    private let toggleReadyUseCase: ToggleReadyUseCase
    private let startGameUseCase: StartGameUseCase
    private let leaveRoomUseCase: LeaveRoomUseCase
    private let kickPlayerUseCase: KickPlayerUseCase
    private var roomId: String?
    private var currentUserId: String?
    private var playerObservationTask: Task<Void, Never>?
    private var roomObservationTask: Task<Void, Never>?
    private var isLeavingRoom = false
    
    // MARK: - Initialization
    
    init(
        observeRoomUseCase: ObserveRoomUseCase,
        toggleReadyUseCase: ToggleReadyUseCase,
        startGameUseCase: StartGameUseCase,
        leaveRoomUseCase: LeaveRoomUseCase,
        kickPlayerUseCase: KickPlayerUseCase
    ) {
        self.observeRoomUseCase = observeRoomUseCase
        self.toggleReadyUseCase = toggleReadyUseCase
        self.startGameUseCase = startGameUseCase
        self.leaveRoomUseCase = leaveRoomUseCase
        self.kickPlayerUseCase = kickPlayerUseCase
        Logger.ui("WaitingRoomViewModel initialized")
    }
    
    // MARK: - Setup
    
    func setup(roomId: String, currentUserId: String) {
        self.roomId = roomId
        self.currentUserId = currentUserId
    }

    func startObserving() async {
        guard let roomId else { return }
        isLoading = true

        do {
            let room = try await observeRoomUseCase.load(roomId: roomId)
            self.room = room
            self.players = room.players
            if let currentUserId,
               let currentPlayer = room.players.first(where: { $0.id == currentUserId }) {
                isReady = currentPlayer.isReady
            }
            isLoading = false
        } catch {
            self.error = error.localizedDescription
            isLoading = false
            Logger.error(error, message: "Failed to load room")
            return
        }

        playerObservationTask?.cancel()
        roomObservationTask?.cancel()

        playerObservationTask = Task { [weak self] in
            guard let self, let roomId = self.roomId else { return }
            for await updatedPlayers in self.observeRoomUseCase.observePlayers(roomId: roomId) {
                await MainActor.run {
                    guard !self.isLeavingRoom else { return }
                    let currentUserId = self.currentUserId ?? ""
                    let wasInRoom = self.players.contains { $0.id == currentUserId }
                    let stillInRoom = updatedPlayers.contains { $0.id == currentUserId }
                    if wasInRoom && !stillInRoom && !currentUserId.isEmpty {
                        self.showKickedAlert = true
                        return
                    }
                    self.players = updatedPlayers
                    if var room = self.room {
                        room.players = updatedPlayers
                        self.room = room
                    }
                }
            }
        }

        roomObservationTask = Task { [weak self] in
            guard let self, let roomId = self.roomId else { return }
            for await updatedRoom in self.observeRoomUseCase.observeRoom(roomId: roomId) {
                await MainActor.run {
                    guard let updatedRoom else {
                        self.showRoomDeletedAlert = true
                        return
                    }
                    if updatedRoom.status == .playing {
                        self.startedGameId = updatedRoom.id
                        return
                    }
                    var room = updatedRoom
                    room.players = self.players
                    self.room = room
                }
            }
        }
    }

    func stopObserving() {
        playerObservationTask?.cancel()
        roomObservationTask?.cancel()
        playerObservationTask = nil
        roomObservationTask = nil
    }
    
    // MARK: - Actions
    
    func toggleReady() {
        guard let roomId = roomId, let userId = currentUserId else { return }
        
        isLoading = true
        
        Task {
            do {
                let newReadyState = !isReady
                try await toggleReadyUseCase.execute(
                    roomId: roomId,
                    playerId: userId,
                    isReady: newReadyState
                )
                isReady = newReadyState
                Logger.info("Ready state updated: \(newReadyState)")
            } catch {
                self.error = error.localizedDescription
                Logger.error(error, message: "Failed to update ready state")
            }
            
            isLoading = false
        }
    }
    
    func startGame() async -> String? {
        guard let roomId = roomId else { return nil }
        
        isStartingGame = true
        
        do {
            let gameId = try await startGameUseCase.execute(roomId: roomId)
            
            Logger.info("Game started: \(gameId)")
            isStartingGame = false
            return gameId
        } catch {
            self.error = error.localizedDescription
            Logger.error(error, message: "Failed to start game")
            isStartingGame = false
            return nil
        }
    }
    
    func leaveRoom() async {
        guard let roomId = roomId, let userId = currentUserId else { return }
        
        isLoading = true
        isLeavingRoom = true
        
        do {
            try await leaveRoomUseCase.execute(roomId: roomId, playerId: userId)
            Logger.info("Left room: \(roomId)")
        } catch {
            self.error = error.localizedDescription
            Logger.error(error, message: "Failed to leave room")
        }
        
        isLoading = false
    }
    
    func kickPlayer(_ playerId: String) async {
        guard let roomId = roomId else { return }
        
        isLoading = true
        
        do {
            try await kickPlayerUseCase.execute(roomId: roomId, playerId: playerId)
            Logger.info("Kicked player: \(playerId)")
        } catch {
            self.error = error.localizedDescription
            Logger.error(error, message: "Failed to kick player")
        }
        
        isLoading = false
    }
}
