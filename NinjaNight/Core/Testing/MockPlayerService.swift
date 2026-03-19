//
//  MockPlayerService.swift
//  NinjaNight
//
//  Created for testing purposes
//

import Foundation
import Combine

// MARK: - MockPlayerService

/// 用於測試的虛擬玩家服務
/// 可以建立/刪除虛擬玩家到 Firestore
@MainActor
final class MockPlayerService: ObservableObject {
    
    // MARK: - Published
    
    @Published var mockPlayers: [Player] = []
    @Published var isLoading = false
    
    // MARK: - Properties
    
    private var roomId: String?
    private var maxPlayers: Int = 11
    private var totalPlayerCount: Int = 0
    private let firestoreService: FirestoreService
    
    private let mockNames = [
        "小明", "小華", "阿強", "美美", "小龍",
        "志明", "春嬌", "阿傑", "小玉", "大雄"
    ]
    
    // MARK: - Static mock ID prefix
    
    private static let mockIdPrefix = "mock_"
    
    /// 檢查玩家是否為虛擬玩家
    static func isMockPlayer(_ player: Player) -> Bool {
        player.id.hasPrefix(mockIdPrefix)
    }
    
    /// 是否已達房間人數上限
    var isRoomFull: Bool {
        totalPlayerCount >= maxPlayers
    }

    // MARK: - Initialization

    init(firestoreService: FirestoreService) {
        self.firestoreService = firestoreService
    }
    
    // MARK: - Setup
    
    func setup(roomId: String, existingPlayers: [Player], maxPlayers: Int = 11) {
        self.roomId = roomId
        self.maxPlayers = maxPlayers
        self.totalPlayerCount = existingPlayers.count
        // 從現有玩家中識別虛擬玩家
        self.mockPlayers = existingPlayers.filter { Self.isMockPlayer($0) }
        Logger.info("MockPlayerService setup with \(mockPlayers.count) existing mock players, total: \(totalPlayerCount)/\(maxPlayers)")
    }
    
    // MARK: - Actions
    
    /// 添加一個虛擬玩家
    func addMockPlayer() async {
        guard let roomId = roomId else { return }
        
        guard !isRoomFull else {
            Logger.warning("⚠️ Room is full (\(totalPlayerCount)/\(maxPlayers)), cannot add mock player")
            return
        }
        
        isLoading = true
        
        let mockId = "\(Self.mockIdPrefix)\(UUID().uuidString.prefix(8))"
        let randomName = mockNames.randomElement() ?? "玩家"
        let uniqueName = "\(randomName)_\(mockPlayers.count + 1)"
        
        let player = Player(
            id: mockId,
            userId: mockId,
            displayName: uniqueName,
            isHost: false,
            isReady: false
        )
        
        do {
            try await firestoreService.addPlayer(roomId: roomId, player: player)
            mockPlayers.append(player)
            totalPlayerCount += 1
            Logger.info("Mock player added: \(uniqueName) (\(totalPlayerCount)/\(maxPlayers))")
        } catch {
            Logger.error(error, message: "Failed to add mock player")
        }
        
        isLoading = false
    }
    
    /// 刪除一個虛擬玩家
    func removeMockPlayer(_ player: Player) async {
        guard let roomId = roomId else {
            Logger.error("Room ID is nil, cannot remove player")
            return
        }
        
        isLoading = true
        
        do {
            try await firestoreService.removePlayer(roomId: roomId, playerId: player.id)
            mockPlayers.removeAll { $0.id == player.id }
            totalPlayerCount -= 1
            Logger.info("Mock player removed: \(player.displayName) (\(totalPlayerCount)/\(maxPlayers))")
        } catch {
            Logger.error(error, message: "Failed to remove mock player: \(player.id)")
        }
        
        isLoading = false
    }
    
    /// 刪除最後一個虛擬玩家
    func removeLastMockPlayer() async {
        guard let lastPlayer = mockPlayers.last else { return }
        await removeMockPlayer(lastPlayer)
    }
    
    /// 切換虛擬玩家的準備狀態
    func toggleMockPlayerReady(_ player: Player) async {
        guard let roomId = roomId,
              let index = mockPlayers.firstIndex(where: { $0.id == player.id }) else {
            return
        }
        
        isLoading = true
        
        var updatedPlayer = player
        updatedPlayer.isReady.toggle()
        
        do {
            try await firestoreService.updatePlayer(roomId: roomId, player: updatedPlayer)
            mockPlayers[index] = updatedPlayer
            Logger.info("Mock player ready toggled: \(player.displayName) -> \(updatedPlayer.isReady)")
        } catch {
            Logger.error(error, message: "Failed to toggle mock player ready")
        }
        
        isLoading = false
    }
    
    /// 設置所有虛擬玩家為準備
    func setAllMockPlayersReady() async {
        for player in mockPlayers where !player.isReady {
            await toggleMockPlayerReady(player)
        }
    }
    
    /// 刪除所有虛擬玩家
    func removeAllMockPlayers() async {
        // 複製一份避免修改時遍歷問題
        let playersToRemove = mockPlayers
        for player in playersToRemove {
            await removeMockPlayer(player)
        }
    }
}
