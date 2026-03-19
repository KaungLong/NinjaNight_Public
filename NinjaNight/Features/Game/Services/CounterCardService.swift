//
//  CounterCardService.swift
//  NinjaNight
//
//  反制牌服務
//  從 GameViewModel 提取的反制牌處理邏輯
//  負責反制牌狀態判斷、提交選擇和殉道者標記處理
//

import Foundation
import SwiftUI
import Combine

// NOTE: CounterResponse enum 定義在 GameViewModel.swift 中
// 未來可以移到共用的 Entities 目錄

// MARK: - CounterCardService

/// 反制牌服務
/// 負責處理反制牌相關的所有邏輯
@MainActor
final class CounterCardService: ObservableObject, CounterCardSyncConfiguring {
    
    // MARK: - Published State
    
    /// 是否應該顯示反制牌提示
    @Published private(set) var shouldShowCounterPrompt: Bool = false
    
    /// 是否應該顯示死亡確認提示（無反制牌時）
    @Published private(set) var shouldShowDeathConfirmation: Bool = false
    
    /// 是否應該顯示還施僧反擊通知（攻擊者端）
    @Published private(set) var shouldShowReflectorNotify: Bool = false
    
    /// 可用的反制牌列表
    @Published private(set) var availableCounters: [NinjaCard] = []
    
    /// 攻擊者資訊
    @Published private(set) var attackerInfo: AttackerInfo?
    
    /// 待顯示的殉道者標記獲取事件
    @Published var pendingMartyrAwardEvents: [HonorTokenAwardEvent] = []
    
    // MARK: - Private Properties
    
    private var syncService: (any GameSessionGateway)?
    private let playerId: String
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    init(playerId: String) {
        self.playerId = playerId
        Logger.game("CounterCardService initialized for player: \(playerId)")
    }
    
    // MARK: - Configuration
    
    /// 設置同步服務
    func configure(syncService: any GameSessionGateway) {
        self.syncService = syncService
    }
    
    /// 訂閱 GameState 事件 source
    func subscribe(
        interactionRequested: AnyPublisher<PendingInteraction, Never>,
        martyrAwardReceived: AnyPublisher<MartyrTokenAward, Never>
    ) {
        interactionRequested
            .receive(on: RunLoop.main)
            .sink { [weak self] interaction in
                self?.handleInteractionRequest(interaction)
            }
            .store(in: &cancellables)
        
        martyrAwardReceived
            .receive(on: RunLoop.main)
            .sink { [weak self] award in
                self?.handleMartyrAward(award)
            }
            .store(in: &cancellables)
        
        Logger.game("CounterCardService subscribed to GameStateManager events")
    }
    
    // MARK: - Public Methods
    
    /// 評估是否應該顯示反制提示
    /// - Parameters:
    ///   - pendingInteraction: 待處理的互動
    ///   - myHand: 玩家當前手牌
    func evaluateCounterPrompt(
        pendingInteraction: PendingInteraction?,
        myHand: [NinjaCard]
    ) {
        guard let interaction = pendingInteraction,
              interaction.toPlayerId == playerId,
              interaction.status == .waiting else {
            // 沒有針對我的待處理互動
            resetState()
            return
        }
        
        switch interaction.type {
        case .counterAttack:
            // 被攻擊，檢查是否有反制牌
            let counters = myHand.filter { $0.type.isCounterCard }
            availableCounters = counters
            
            // 解析攻擊者資訊
            attackerInfo = parseAttackerInfo(from: interaction)
            
            if counters.isEmpty {
                // 沒有反制牌，顯示死亡確認
                shouldShowCounterPrompt = false
                shouldShowDeathConfirmation = true
                shouldShowReflectorNotify = false
                Logger.gameImportant("🎯 [Counter] No counter cards available, showing death confirmation")
            } else {
                // 有反制牌，顯示選擇
                shouldShowCounterPrompt = true
                shouldShowDeathConfirmation = false
                shouldShowReflectorNotify = false
                Logger.gameImportant("🎯 [Counter] \(counters.count) counter cards available")
            }
            
        case .reflectorNotify:
            // 我是攻擊者，被還施僧反擊了
            shouldShowCounterPrompt = false
            shouldShowDeathConfirmation = false
            shouldShowReflectorNotify = true
            
            // 解析使用還施僧的玩家資訊
            attackerInfo = parseReflectorUser(from: interaction)
            Logger.gameImportant("🪞 [Counter] Reflector used against me!")
            
        default:
            resetState()
        }
    }
    
    /// 提交反制回應
    func submitCounterResponse(_ response: CounterResponse) async {
        guard let syncService = syncService else {
            Logger.error("❌ [Counter] SyncService not configured")
            return
        }
        
        Logger.gameImportant("🛡️ [Counter] Submitting response: \(response)")
        
        do {
            let reactionData: SubmissionData.ReactionData
            
            switch response {
            case .useCounter(let card):
                reactionData = SubmissionData.ReactionData(
                    interactionId: UUID().uuidString,
                    accept: true,
                    data: [
                        "counterType": card.type.rawValue,
                        "cardId": card.id.uuidString
                    ]
                )
                Logger.gameImportant("🛡️ [Counter] Using \(card.type.displayName)")
                
            case .decline:
                reactionData = SubmissionData.ReactionData(
                    interactionId: UUID().uuidString,
                    accept: false,
                    data: ["reason": "declined"]
                )
                Logger.gameImportant("🛡️ [Counter] Declined to use counter card")
                
            case .confirmDeath:
                reactionData = SubmissionData.ReactionData(
                    interactionId: UUID().uuidString,
                    accept: false,
                    data: ["reason": "no_counter"]
                )
                Logger.gameImportant("🛡️ [Counter] Confirmed death (no counter cards)")
            }
            
            let submission = GameSubmission(
                playerId: playerId,
                type: .reaction,
                data: .reaction(reactionData)
            )
            try await syncService.submitAction(submission)
            
            Logger.gameImportant("✅ [Counter] Reaction submitted to Firebase")
            
            // 提交後重置狀態
            resetState()
            
        } catch {
            Logger.error("❌ [Counter] Failed to submit counter response: \(error)")
        }
    }
    
    /// 攻擊者確認還施僧反擊（攻擊者死亡）
    func submitReflectorConfirm() async {
        guard let syncService = syncService else {
            Logger.error("❌ [Counter] SyncService not configured")
            return
        }
        
        Logger.gameImportant("🪞 [Counter] Attacker confirming reflector death")
        
        do {
            // 執行攻擊者（自己）死亡
            try await syncService.killPlayer(playerId)
            
            // 清除互動
            try await syncService.setPendingInteraction(nil)
            
            Logger.gameImportant("💀 [Counter] Attacker died from Reflector")
            
            // 重置狀態
            resetState()
            
        } catch {
            Logger.error("❌ [Counter] Failed to confirm reflector: \(error)")
        }
    }
    
    /// 清除殉道者標記提示
    func clearMartyrAwardEvents() {
        pendingMartyrAwardEvents.removeAll()
    }
    
    // MARK: - Private Methods
    
    private func resetState() {
        shouldShowCounterPrompt = false
        shouldShowDeathConfirmation = false
        shouldShowReflectorNotify = false
        availableCounters = []
        attackerInfo = nil
    }
    
    private func handleInteractionRequest(_ interaction: PendingInteraction) {
        Logger.gameImportant("🔔 [Counter] Handling interaction request: \(interaction.type)")
        // UI 會透過 evaluateCounterPrompt 方法更新狀態
    }
    
    private func handleMartyrAward(_ award: MartyrTokenAward) {
        let event = HonorTokenAwardEvent(
            playerId: award.playerId,
            playerName: award.playerName,
            reason: .martyrCounter,
            token: award.token
        )
        pendingMartyrAwardEvents = [event]
        Logger.gameImportant("🙏 [Martyr] Showing honor token overlay: +\(award.token.value.rawValue) points")
    }
    
    private func parseAttackerInfo(from interaction: PendingInteraction) -> AttackerInfo? {
        guard let data = interaction.data else { return nil }
        
        let attackerId = data["attackerId"] ?? interaction.fromPlayerId
        let attackerName = data["attackerName"] ?? "未知攻擊者"
        let cardTypeRaw = data["cardType"] ?? ""
        let cardType = NinjaCardType(rawValue: cardTypeRaw) ?? .blindAssassin
        
        return AttackerInfo(
            playerId: attackerId,
            playerName: attackerName,
            cardType: cardType
        )
    }
    
    private func parseReflectorUser(from interaction: PendingInteraction) -> AttackerInfo? {
        guard let data = interaction.data else { return nil }
        
        let userId = data["reflectorUserId"] ?? interaction.fromPlayerId
        let userName = data["reflectorUserName"] ?? "未知玩家"
        
        return AttackerInfo(
            playerId: userId,
            playerName: userName,
            cardType: .reflector
        )
    }
}

// MARK: - AttackerInfo

/// 攻擊者資訊
struct AttackerInfo {
    let playerId: String
    let playerName: String
    let cardType: NinjaCardType
}
