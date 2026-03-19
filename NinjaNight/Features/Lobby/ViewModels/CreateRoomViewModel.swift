//
//  CreateRoomViewModel.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Combine

// MARK: - CreateRoomViewModel

/// 建立房間 ViewModel
@MainActor
final class CreateRoomViewModel: ObservableObject {
    
    // MARK: - Constants
    
    private enum VMConstants {
        static let minPlayers = 4
        static let maxPlayers = 11
        static let defaultPlayers = 8
    }
    
    // MARK: - Published Properties
    
    @Published var maxPlayers: Int = VMConstants.defaultPlayers
    @Published var isCreating = false
    @Published var createdRoom: Room?
    @Published var error: RoomError?
    
    // MARK: - Computed Properties
    
    var minPlayers: Int { VMConstants.minPlayers }
    var maxPlayersLimit: Int { VMConstants.maxPlayers }
    
    // MARK: - Dependencies
    
    private let createRoomUseCase: CreateRoomUseCase
    private let loadCurrentUserUseCase: LoadCurrentUserUseCase
    
    // MARK: - Initialization
    
    init(createRoomUseCase: CreateRoomUseCase, loadCurrentUserUseCase: LoadCurrentUserUseCase) {
        self.createRoomUseCase = createRoomUseCase
        self.loadCurrentUserUseCase = loadCurrentUserUseCase
        Logger.ui("CreateRoomViewModel initialized")
    }
    
    // MARK: - Actions
    
    func createRoom() async {
        isCreating = true
        error = nil
        
        do {
            guard let currentUser = await loadCurrentUserUseCase.execute() else {
                throw RoomError.createFailed("請先登入")
            }
            
            let room = try await createRoomUseCase.execute(
                host: Player(
                    id: currentUser.id,
                    userId: currentUser.id,
                    displayName: currentUser.displayName,
                    isHost: true,
                    isReady: true
                ),
                maxPlayers: maxPlayers
            )
            createdRoom = room
            Logger.info("Room created: \(room.roomCode)")
        } catch let roomError as RoomError {
            error = roomError
            Logger.error(roomError, message: "Create room failed")
        } catch {
            self.error = .unknown(error)
            Logger.error(error, message: "Create room failed")
        }
        
        isCreating = false
    }
    
    func reset() {
        maxPlayers = VMConstants.defaultPlayers
        error = nil
        createdRoom = nil
    }
}
