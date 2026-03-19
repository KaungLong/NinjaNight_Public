//
//  TestControlSheet.swift
//  NinjaNight
//
//  Created for testing purposes
//

import SwiftUI

// MARK: - TestControlSheet

/// 測試控制彈窗
/// 用於管理虛擬玩家進行測試
struct TestControlSheet: View {
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var mockPlayerService: MockPlayerService
    @State private var hostStartingHandSlots: [HostStartingHandSlot] = Array(repeating: HostStartingHandSlot(), count: 3)
    @State private var showPresetError = false
    @State private var presetErrorMessage = ""
    
    let roomId: String
    let existingPlayers: [Player]
    let maxPlayers: Int

    init(
        mockPlayerService: MockPlayerService,
        roomId: String,
        existingPlayers: [Player],
        maxPlayers: Int
    ) {
        self._mockPlayerService = StateObject(wrappedValue: mockPlayerService)
        self.roomId = roomId
        self.existingPlayers = existingPlayers
        self.maxPlayers = maxPlayers
    }
    
    var body: some View {
        NavigationStack {
            List {
                // 統計資訊
                Section("房間狀態") {
                    HStack {
                        Text("真實玩家")
                        Spacer()
                        Text("\(realPlayerCount)")
                            .foregroundStyle(.secondary)
                    }
                    
                    HStack {
                        Text("虛擬玩家")
                        Spacer()
                        Text("\(mockPlayerService.mockPlayers.count)")
                            .foregroundStyle(.orange)
                    }
                    
                    HStack {
                        Text("總計 / 上限")
                        Spacer()
                        Text("\(existingPlayers.count) / \(maxPlayers)")
                            .foregroundStyle(.secondary)
                    }
                }
                
                // 快速操作
                Section("快速操作") {
                    Button {
                        Task {
                            await mockPlayerService.addMockPlayer()
                        }
                    } label: {
                        HStack {
                            Image(systemName: "person.badge.plus")
                                .foregroundStyle(.green)
                            Text("添加虛擬玩家")
                        }
                    }
                    .disabled(mockPlayerService.isRoomFull || mockPlayerService.isLoading)
                    
                    Button {
                        Task {
                            await mockPlayerService.removeLastMockPlayer()
                        }
                    } label: {
                        HStack {
                            Image(systemName: "person.badge.minus")
                                .foregroundStyle(.red)
                            Text("移除最後一個虛擬玩家")
                        }
                    }
                    .disabled(mockPlayerService.mockPlayers.isEmpty || mockPlayerService.isLoading)
                    
                    Button {
                        Task {
                            await mockPlayerService.setAllMockPlayersReady()
                        }
                    } label: {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text("全部虛擬玩家準備")
                        }
                    }
                    .disabled(mockPlayerService.mockPlayers.isEmpty || mockPlayerService.isLoading)
                    
                    Button(role: .destructive) {
                        Task {
                            await mockPlayerService.removeAllMockPlayers()
                        }
                    } label: {
                        HStack {
                            Image(systemName: "trash")
                            Text("移除所有虛擬玩家")
                        }
                    }
                    .disabled(mockPlayerService.mockPlayers.isEmpty || mockPlayerService.isLoading)
                }
                
                // Host 起始手牌預設（Debug 專用）
                Section("房主起始手牌（Debug）") {
                    Text("最多指定 3 張。可精確指定牌種與編號（主動牌 1~6），會從牌庫抽出並優先分配給房主。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    ForEach(0..<3, id: \.self) { index in
                        HStack {
                            Text("第 \(index + 1) 張")
                            
                            Spacer()
                            
                            VStack(alignment: .trailing, spacing: 6) {
                                Menu {
                                    Button("不指定") {
                                        setSlotType(nil, at: index)
                                    }
                                    
                                    Divider()
                                    
                                    ForEach(NinjaCardType.allCases, id: \.self) { type in
                                        Button {
                                            setSlotType(type, at: index)
                                        } label: {
                                            Label(type.displayName, systemImage: type.iconName)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        if let selectedType = hostStartingHandSlots[index].type {
                                            Image(systemName: selectedType.iconName)
                                                .foregroundStyle(selectedType.themeColor)
                                            Text(selectedType.displayName)
                                                .foregroundStyle(.primary)
                                        } else {
                                            Text("未指定")
                                                .foregroundStyle(.secondary)
                                        }
                                        
                                        Image(systemName: "chevron.up.chevron.down")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                
                                if let selectedType = hostStartingHandSlots[index].type {
                                    Menu {
                                        ForEach(availableNumbers(for: selectedType), id: \.self) { number in
                                            Button {
                                                setSlotNumber(number, at: index)
                                            } label: {
                                                Text("編號 #\(number)")
                                            }
                                        }
                                    } label: {
                                        Text("編號 #\(hostStartingHandSlots[index].resolvedNumber)")
                                            .font(.caption)
                                            .foregroundStyle(selectedType.isActiveCard ? Theme.honorTokenColor : .secondary)
                                    }
                                }
                            }
                        }
                    }
                    
                    HStack(spacing: 10) {
                        Button("套用設定") {
                            _ = commitHostStartingHandPreset(showAlertOnError: true)
                        }
                        .buttonStyle(.borderedProminent)
                        
                        Button("清除預設") {
                            clearHostStartingHandPreset()
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    Text(currentHostPresetDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                // 虛擬玩家列表
                if !mockPlayerService.mockPlayers.isEmpty {
                    Section("虛擬玩家列表") {
                        ForEach(mockPlayerService.mockPlayers) { player in
                            MockPlayerRow(
                                player: player,
                                onToggleReady: {
                                    Task {
                                        await mockPlayerService.toggleMockPlayerReady(player)
                                    }
                                },
                                onRemove: {
                                    Task {
                                        await mockPlayerService.removeMockPlayer(player)
                                    }
                                }
                            )
                        }
                    }
                }
                
                // 預設測試情境
                Section("預設情境") {
                    Button {
                        Task {
                            await setupScenario(playerCount: 4)
                        }
                    } label: {
                        Text("🎮 4 人遊戲 (最小)")
                    }
                    .disabled(mockPlayerService.isLoading)
                    
                    Button {
                        Task {
                            await setupScenario(playerCount: 5)
                        }
                    } label: {
                        Text("⚔️ 5 人遊戲 (有浪人)")
                    }
                    .disabled(mockPlayerService.isLoading)
                    
                    Button {
                        Task {
                            await setupScenario(playerCount: 6)
                        }
                    } label: {
                        Text("🎯 6 人遊戲 (標準)")
                    }
                    .disabled(mockPlayerService.isLoading)
                }
            }
            .navigationTitle("🔧 測試控制")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
            .overlay {
                if mockPlayerService.isLoading {
                    ProgressView()
                        .padding()
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .onAppear {
            mockPlayerService.setup(roomId: roomId, existingPlayers: existingPlayers, maxPlayers: maxPlayers)
            syncHostStartingHandPresetFromDebugConfig()
        }
        .onDisappear {
            _ = commitHostStartingHandPreset(showAlertOnError: false)
        }
        .alert("無法套用預設", isPresented: $showPresetError) {
            Button("確定", role: .cancel) {}
        } message: {
            Text(presetErrorMessage)
        }
    }
    
    // MARK: - Computed Properties
    
    private var realPlayerCount: Int {
        existingPlayers.count - mockPlayerService.mockPlayers.count
    }
    
    private var currentHostPresetDescription: String {
        let presets = GameSetupHelper.resolvedHostPreAssignedPresets(limit: 3)
        guard !presets.isEmpty else {
            return "目前生效：無（維持隨機起始手牌）"
        }
        
        let names = presets.map(\.displayText).joined(separator: "、")
        return "目前生效：\(names)"
    }
    
    // MARK: - Scenario Setup
    
    private func setupScenario(playerCount: Int) async {
        let targetCount = min(playerCount, maxPlayers)
        let currentTotal = existingPlayers.count
        let difference = targetCount - currentTotal
        
        if difference > 0 {
            // 需要添加玩家（addMockPlayer 內部也有容量檢查）
            for _ in 0..<difference {
                await mockPlayerService.addMockPlayer()
            }
        } else if difference < 0 {
            // 需要移除玩家（只移除虛擬玩家）
            let toRemove = min(-difference, mockPlayerService.mockPlayers.count)
            for _ in 0..<toRemove {
                await mockPlayerService.removeLastMockPlayer()
            }
        }
        
        // 設置所有虛擬玩家為準備
        await mockPlayerService.setAllMockPlayersReady()
    }
    
    // MARK: - Host Starting Hand Preset
    
    private func syncHostStartingHandPresetFromDebugConfig() {
        let existing = GameSetupHelper.resolvedHostPreAssignedPresets(limit: 3)
        var mapped = existing.map { HostStartingHandSlot(type: $0.type, number: $0.resolvedNumber) }
        mapped.append(contentsOf: Array(repeating: HostStartingHandSlot(), count: max(0, 3 - mapped.count)))
        hostStartingHandSlots = mapped
    }
    
    private func commitHostStartingHandPreset(showAlertOnError: Bool) -> Bool {
        let selected = hostStartingHandSlots.compactMap { slot -> HostPreAssignedCardPreset? in
            guard let type = slot.type else { return nil }
            let number = type.isActiveCard ? slot.resolvedNumber : 0
            return HostPreAssignedCardPreset(type: type, number: number)
        }
        
        var dedup = Set<String>()
        for preset in selected {
            let key = "\(preset.type.rawValue)#\(preset.resolvedNumber)"
            if !dedup.insert(key).inserted {
                presetErrorMessage = "重複指定了 \(preset.displayText)。每張牌在牌庫只有一張，請改成不同編號。"
                if showAlertOnError {
                    showPresetError = true
                }
                return false
            }
        }
        
        GameSetupHelper.hostPreAssignedCards = selected.isEmpty ? nil : selected
        GameSetupHelper.hostPreAssignedCardTypes = selected.isEmpty ? nil : selected.map(\.type)
        
        let activeNumbers = Set(selected.filter { $0.type.isActiveCard }.map(\.resolvedNumber))
        GameSetupHelper.hostPreAssignedCardNumber = activeNumbers.count == 1 ? activeNumbers.first : nil
        
        Logger.gameImportant("🎯 [Debug] Updated host starting hand preset: \(selected.map(\.displayText))")
        return true
    }
    
    private func clearHostStartingHandPreset() {
        hostStartingHandSlots = Array(repeating: HostStartingHandSlot(), count: 3)
        GameSetupHelper.hostPreAssignedCards = nil
        GameSetupHelper.hostPreAssignedCardTypes = nil
        GameSetupHelper.hostPreAssignedCardNumber = nil
        
        Logger.gameImportant("🎯 [Debug] Cleared host starting hand preset")
    }
    
    private func setSlotType(_ type: NinjaCardType?, at index: Int) {
        guard hostStartingHandSlots.indices.contains(index) else { return }
        
        guard let type else {
            hostStartingHandSlots[index] = HostStartingHandSlot()
            _ = commitHostStartingHandPreset(showAlertOnError: false)
            return
        }
        
        hostStartingHandSlots[index].type = type
        if type.isActiveCard {
            let current = hostStartingHandSlots[index].number
            hostStartingHandSlots[index].number = min(max(current, 1), 6)
        } else {
            hostStartingHandSlots[index].number = 0
        }
        
        _ = commitHostStartingHandPreset(showAlertOnError: false)
    }
    
    private func setSlotNumber(_ number: Int, at index: Int) {
        guard hostStartingHandSlots.indices.contains(index),
              let type = hostStartingHandSlots[index].type else { return }
        
        hostStartingHandSlots[index].number = type.isActiveCard ? min(max(number, 1), 6) : 0
        _ = commitHostStartingHandPreset(showAlertOnError: false)
    }
    
    private func availableNumbers(for type: NinjaCardType) -> [Int] {
        type.isActiveCard ? Array(1...6) : [0]
    }
}

private struct HostStartingHandSlot: Equatable {
    var type: NinjaCardType?
    var number: Int = 1
    
    var resolvedNumber: Int {
        guard let type else { return 0 }
        if type.isActiveCard {
            return min(max(number, 1), 6)
        }
        return 0
    }
}

// MARK: - MockPlayerRow

struct MockPlayerRow: View {
    let player: Player
    var onToggleReady: () -> Void
    var onRemove: () -> Void
    
    var body: some View {
        HStack {
            // 玩家資訊
            VStack(alignment: .leading, spacing: 2) {
                Text(player.displayName)
                    .font(.body)
                
                Text("ID: \(player.id.prefix(12))...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            // 準備狀態
            Button {
                onToggleReady()
            } label: {
                Image(systemName: player.isReady ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(player.isReady ? .green : .gray)
                    .font(.title2)
            }
            .buttonStyle(.borderless)
            
            // 刪除按鈕
            Button(role: .destructive) {
                onRemove()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.red)
                    .font(.title2)
            }
            .buttonStyle(.borderless)
        }
    }
}
