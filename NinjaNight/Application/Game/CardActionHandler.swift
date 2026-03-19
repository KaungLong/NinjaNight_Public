//
//  CardActionHandler.swift
//  NinjaNight
//
//  GameViewModel 拆分 - 負責卡牌選擇與執行
//

import Foundation
import Combine

// MARK: - CardActionHandlerDelegate

/// CardActionHandler 委派協議
@MainActor
protocol CardActionHandlerDelegate: AnyObject {
    func cardActionHandler(_ handler: CardActionHandler, didCompleteWithError error: Error?)
    func cardActionHandler(_ handler: CardActionHandler, didSelectCards indices: Set<Int>)
    func cardActionHandler(_ handler: CardActionHandler, didSelectTargets targetIds: [String])
}

// MARK: - CardActionHandler

/// 卡牌操作處理器
/// 負責卡牌選擇、確認和提交
@MainActor
final class CardActionHandler: ObservableObject {
    
    // MARK: - Properties
    
    private weak var context: HandlerContext?
    private weak var delegate: CardActionHandlerDelegate?
    private var cancellables = Set<AnyCancellable>()
    
    /// 目標驗證器
    private let targetValidator = DefaultTargetValidator()
    
    // MARK: - Published State
    
    /// 選中的卡牌索引
    @Published var selectedCardIndices: Set<Int> = []
    
    /// 選中的目標 ID
    @Published var selectedTargetIds: [String] = []
    
    /// 目標選擇限制（1 為單選，>1 為多選）
    @Published var selectionLimit: Int = 1
    
    // MARK: - Initialization
    
    init() {}
    
    // MARK: - Setup
    
    func setContext(_ context: HandlerContext) {
        self.context = context
    }
    
    func setDelegate(_ delegate: CardActionHandlerDelegate) {
        self.delegate = delegate
    }
    
    // MARK: - Convenience Accessors
    
    private var syncService: (any GameSessionGateway)? { context?.syncService }
    private var playerId: String { context?.playerId ?? "" }
    private var myHand: [NinjaCard] { context?.myHand ?? [] }
    
    // MARK: - Computed Properties
    
    /// 當前效果的合法目標
    var validTargets: [Player] {
        guard let context = context,
              let execution = context.currentExecution else { return [] }
        
        guard let ninjaCardType = NinjaCardType(rawValue: execution.cardType) else {
            Logger.error("Invalid card type: \(execution.cardType)")
            return []
        }
        let effect = NinjaCard(type: ninjaCardType, number: execution.cardNumber).cardEffect
        let gameContext = makeGameContext()
        
        guard let validContext = gameContext else { return [] }
        
        return targetValidator.validTargets(
            for: effect,
            from: execution.playerId,
            in: validContext
        )
    }
    
    // MARK: - Card Selection
    
    /// 切換卡牌選擇狀態
    func toggleCardSelection(at index: Int) {
        guard index >= 0 && index < myHand.count else { return }
        
        if selectedCardIndices.contains(index) {
            selectedCardIndices.remove(index)
        } else {
            selectedCardIndices.insert(index)
        }
        
        delegate?.cardActionHandler(self, didSelectCards: selectedCardIndices)
        Logger.info("🎴 [CardActionHandler] Card selection toggled: \(selectedCardIndices)")
    }
    
    /// 選擇單張卡牌（清除其他選擇）
    func selectSingleCard(at index: Int) {
        guard index >= 0 && index < myHand.count else { return }
        selectedCardIndices = [index]
        delegate?.cardActionHandler(self, didSelectCards: selectedCardIndices)
    }
    
    /// 清除所有卡牌選擇
    func clearCardSelection() {
        selectedCardIndices.removeAll()
        delegate?.cardActionHandler(self, didSelectCards: selectedCardIndices)
    }
    
    // MARK: - Target Selection
    
    /// 設定目標選擇限制
    func setSelectionLimit(_ limit: Int) {
        self.selectionLimit = max(1, limit)
        // 如果當前選擇超過限制，保留前面的
        if selectedTargetIds.count > selectionLimit {
            selectedTargetIds = Array(selectedTargetIds.prefix(selectionLimit))
            delegate?.cardActionHandler(self, didSelectTargets: selectedTargetIds)
        }
    }
    
    /// 切換目標選擇狀態
    func toggleTargetSelection(_ targetId: String) {
        // 檢查是否為合法目標
        // 注意：這裡不強制檢查 validTargets，因為 UI 層通常只會顯示合法目標
        // 但為了安全起見，可以加一個檢查，或者假設 UI 已經過濾
        
        if let index = selectedTargetIds.firstIndex(of: targetId) {
            // 已選中 -> 取消選擇
            selectedTargetIds.remove(at: index)
        } else {
            // 未選中 -> 嘗試選擇
            if selectionLimit == 1 {
                // 單選模式：直接替換
                selectedTargetIds = [targetId]
            } else {
                // 多選模式：檢查是否超過限制
                if selectedTargetIds.count < selectionLimit {
                    selectedTargetIds.append(targetId)
                } else {
                    // 已滿，替換最早選的？或者不動作？
                    // GameViewModel 原邏輯是不動作
                    Logger.warning("⚠️ Target limit reached (\(selectionLimit)), cannot select more")
                    return
                }
            }
        }
        
        delegate?.cardActionHandler(self, didSelectTargets: selectedTargetIds)
        Logger.info("🎯 [CardActionHandler] Target selection toggled: \(selectedTargetIds)")
    }
    
    /// 選擇單一目標（清除其他選擇）
    func selectSingleTarget(_ targetId: String) {
        selectedTargetIds = [targetId]
        delegate?.cardActionHandler(self, didSelectTargets: selectedTargetIds)
    }
    
    /// 清除所有目標選擇
    func clearTargetSelection() {
        selectedTargetIds.removeAll()
        delegate?.cardActionHandler(self, didSelectTargets: selectedTargetIds)
    }
    
    // MARK: - Submission Methods
    
    /// 提交行動選擇
    func submitActionSelection(cards: [NinjaCard]) async -> HandlerResult<Void> {
        if context?.canCurrentPlayerSubmit == false {
            Logger.warning("⚠️ [CardActionHandler] Blocked action submission in observer mode")
            return .failure(GameError.invalidAction)
        }
        guard let syncService = syncService else {
            return .failure(GameError.syncError)
        }
        
        do {
            let data = SubmissionData.action(.init(
                selectedCards: cards.map { .init(type: $0.type.rawValue, number: $0.number) }
            ))
            
            let submission = GameSubmission(
                playerId: playerId,
                type: .actionSelection,
                data: data
            )
            
            try await syncService.submitAction(submission)
            Logger.gameImportant("📤 [CardActionHandler] Action selection submitted")
            delegate?.cardActionHandler(self, didCompleteWithError: nil)
            
            return .success(())
            
        } catch {
            Logger.error("❌ [CardActionHandler] Action submission failed: \(error)")
            delegate?.cardActionHandler(self, didCompleteWithError: error)
            return .failure(error)
        }
    }
    
    /// 提交目標選擇
    func submitTargetSelection(targetIds: [String]) async -> HandlerResult<Void> {
        if context?.canCurrentPlayerSubmit == false {
            Logger.warning("⚠️ [CardActionHandler] Blocked target submission in observer mode")
            return .failure(GameError.invalidAction)
        }
        guard let syncService = syncService else {
            return .failure(GameError.syncError)
        }
        
        // 驗證數量
        if targetIds.isEmpty {
            return .failure(GameError.invalidAction)
        }
        
        if selectionLimit > 1 && targetIds.count < selectionLimit {
             // 如果是多選模式且未滿，是否允許提交？
             // GameViewModel 原邏輯對於 dual requirement 要求 count < 2 則 return
             Logger.warning("⚠️ [CardActionHandler] Target count (\(targetIds.count)) < limit (\(selectionLimit))")
             return .failure(GameError.invalidAction)
        }
        
        do {
            let data = SubmissionData.target(.init(targetIds: targetIds))
            
            let submission = GameSubmission(
                playerId: playerId,
                type: .targetSelection,
                data: data
            )
            
            try await syncService.submitAction(submission)
            Logger.gameImportant("📤 [CardActionHandler] Target selection submitted: \(targetIds)")
            
            // 提交後清除選擇
            await MainActor.run {
                self.selectedTargetIds.removeAll()
            }
            
            delegate?.cardActionHandler(self, didCompleteWithError: nil)
            return .success(())
            
        } catch {
            Logger.error("❌ [CardActionHandler] Target submission failed: \(error)")
            delegate?.cardActionHandler(self, didCompleteWithError: error)
            return .failure(error)
        }
    }
    
    /// 提交確認操作
    func submitConfirmation(confirmed: Bool) async -> HandlerResult<Void> {
        if context?.canCurrentPlayerSubmit == false {
            Logger.warning("⚠️ [CardActionHandler] Blocked confirmation in observer mode")
            return .failure(GameError.invalidAction)
        }
        guard let syncService = syncService else {
            return .failure(GameError.syncError)
        }
        
        do {
            let data = SubmissionData.confirm(confirmed: confirmed)
            
            let submission = GameSubmission(
                playerId: playerId,
                type: .confirmation,
                data: data
            )
            
            try await syncService.submitAction(submission)
            Logger.gameImportant("📤 [CardActionHandler] Confirmation submitted: \(confirmed)")
            delegate?.cardActionHandler(self, didCompleteWithError: nil)
            
            return .success(())
            
        } catch {
            Logger.error("❌ [CardActionHandler] Confirmation failed: \(error)")
            delegate?.cardActionHandler(self, didCompleteWithError: error)
            return .failure(error)
        }
    }
    
    // MARK: - Convenience Methods
    
    /// 確認並提交當前選中的卡牌
    func confirmSelectedCards() async -> HandlerResult<Void> {
        let selectedCards = selectedCardIndices.compactMap { index in
            index < myHand.count ? myHand[index] : nil
        }
        
        guard !selectedCards.isEmpty else {
            return .failure(GameError.invalidAction)
        }
        
        return await submitActionSelection(cards: selectedCards)
    }
    
    /// 確認並提交當前選中的目標
    func confirmSelectedTargets() async -> HandlerResult<Void> {
        guard !selectedTargetIds.isEmpty else {
            return .failure(GameError.invalidAction)
        }
        
        return await submitTargetSelection(targetIds: selectedTargetIds)
    }
    
    // MARK: - State Queries
    
    /// 選中的卡牌
    var selectedCards: [NinjaCard] {
        selectedCardIndices.compactMap { index in
            index < myHand.count ? myHand[index] : nil
        }
    }
    
    /// 是否有選中的卡牌
    var hasSelectedCards: Bool {
        !selectedCardIndices.isEmpty
    }
    
    /// 是否有選中的目標
    var hasSelectedTargets: Bool {
        !selectedTargetIds.isEmpty
    }
    
    /// 重置所有選擇
    func resetAllSelections() {
        clearCardSelection()
        clearTargetSelection()
    }
    
    // MARK: - Private Helpers
    
    private func makeGameContext() -> GameContext? {
        guard let context = context else { return nil }
        return GameContext(
            players: context.roundParticipantPlayers,
            currentPlayerId: context.currentExecution?.playerId ?? context.playerId,
            honorTokens: context.playerHonorTokens
        )
    }
    
}
