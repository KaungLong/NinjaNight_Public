//
//  JoinRoomViewModel.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Combine

// MARK: - JoinRoomViewModel

/// 加入房間 ViewModel
@MainActor
final class JoinRoomViewModel: ObservableObject {
    
    // MARK: - Constants
    
    private enum Constants {
        static let codeLength = 4
    }
    
    // MARK: - Published Properties
    
    @Published var roomCode: String = "" {
        didSet {
            // 過濾非數字字符並限制長度
            let filtered = String(roomCode.filter { $0.isNumber }.prefix(Constants.codeLength))
            if filtered != roomCode {
                roomCode = filtered
            }
        }
    }
    @Published var isJoining = false
    @Published var joinedRoom: Room?
    @Published var error: RoomError?
    
    // MARK: - Computed Properties
    
    var isValidCode: Bool {
        roomCode.count == Constants.codeLength
    }
    
    // MARK: - Dependencies
    
    private let joinRoomUseCase: JoinRoomUseCase
    private let loadCurrentUserUseCase: LoadCurrentUserUseCase
    
    // MARK: - Initialization
    
    init(joinRoomUseCase: JoinRoomUseCase, loadCurrentUserUseCase: LoadCurrentUserUseCase) {
        self.joinRoomUseCase = joinRoomUseCase
        self.loadCurrentUserUseCase = loadCurrentUserUseCase
        Logger.ui("JoinRoomViewModel initialized")
    }
    
    // MARK: - Actions
    
    func joinRoom() async {
        guard isValidCode else { return }
        
        isJoining = true
        error = nil
        
        do {
            guard let currentUser = await loadCurrentUserUseCase.execute() else {
                throw RoomError.joinFailed("請先登入")
            }
            
            let player = Player(
                id: currentUser.id,
                userId: currentUser.id,
                displayName: currentUser.displayName
            )
            
            let room = try await joinRoomUseCase.execute(
                roomCode: roomCode,
                player: player
            )
            joinedRoom = room
            Logger.info("Room joined: \(room.roomCode)")
        } catch let roomError as RoomError {
            error = roomError
            Logger.error(roomError, message: "Join room failed")
        } catch {
            self.error = .unknown(error)
            Logger.error(error, message: "Join room failed")
        }
        
        isJoining = false
    }
    
    func reset() {
        roomCode = ""
        error = nil
        joinedRoom = nil
    }
}
