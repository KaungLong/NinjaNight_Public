//
//  DraftHandler.swift
//  NinjaNight
//
//  GameViewModel 拆分 - 負責輪抽階段邏輯
//

import Foundation
import Combine

// MARK: - DraftHandlerDelegate

/// DraftHandler 委派協議
@MainActor
protocol DraftHandlerDelegate: AnyObject {
    func draftHandler(_ handler: DraftHandler, didCompleteWithError error: Error?)
    func draftHandler(_ handler: DraftHandler, didUpdateSelection keptIndex: Int, keptCard: NinjaCard)
}

// MARK: - DraftHandler

/// 輪抽處理器
/// 負責輪抽階段的卡牌選擇和傳遞
@MainActor
final class DraftHandler: ObservableObject {
    
    // MARK: - Properties
    
    private weak var context: HandlerContext?
    private weak var delegate: DraftHandlerDelegate?
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Published State
    
    /// 當前選中的卡牌索引（輪抽選擇用）
    @Published var selectedDraftCardIndex: Int?
    
    // MARK: - Initialization
    
    init() {}
    
    // MARK: - Setup
    
    func setContext(_ context: HandlerContext) {
        self.context = context
    }
    
    func setDelegate(_ delegate: DraftHandlerDelegate) {
        self.delegate = delegate
    }
    
    // MARK: - Convenience Accessors
    
    private var syncService: (any GameSessionGateway)? { context?.syncService }
    private var playerId: String { context?.playerId ?? "" }
    private var round: Int { context?.round ?? 1 }
    private var myHand: [NinjaCard] { context?.myHand ?? [] }
    
    // MARK: - Draft Actions
    
    /// 選擇要保留的卡牌
    func selectCard(at index: Int) {
        guard index >= 0 && index < myHand.count else { return }
        selectedDraftCardIndex = index
        Logger.info("🎴 [DraftHandler] Selected card at index \(index)")
    }
    
    /// 清除選擇
    func clearSelection() {
        selectedDraftCardIndex = nil
    }
    
    /// 提交輪抽選擇
    func submitDraftSelection(keptIndex: Int, keptCard: NinjaCard) async -> HandlerResult<Void> {
        guard let syncService = syncService else {
            return .failure(GameError.syncError)
        }
        
        do {
            let data = SubmissionData.draft(.init(
                round: round,
                keptCardIndex: keptIndex,
                keptCard: .init(type: keptCard.type.rawValue, number: keptCard.number)
            ))
            
            let submission = GameSubmission(
                playerId: playerId,
                type: .draftSelection,
                data: data
            )
            
            try await syncService.submitAction(submission)
            Logger.gameImportant("📤 [DraftHandler] Draft selection submitted")
            
            // 通知 delegate
            delegate?.draftHandler(self, didUpdateSelection: keptIndex, keptCard: keptCard)
            delegate?.draftHandler(self, didCompleteWithError: nil)
            
            return .success(())
            
        } catch {
            Logger.error("❌ [DraftHandler] Draft submission failed: \(error)")
            delegate?.draftHandler(self, didCompleteWithError: error)
            return .failure(error)
        }
    }
    
    /// 確認並提交當前選擇
    func confirmSelection() async -> HandlerResult<Void> {
        guard let selectedIndex = selectedDraftCardIndex else {
            return .failure(GameError.invalidAction)
        }
        
        guard selectedIndex < myHand.count else {
            return .failure(GameError.invalidAction)
        }
        
        let keptCard = myHand[selectedIndex]
        return await submitDraftSelection(keptIndex: selectedIndex, keptCard: keptCard)
    }
    
    // MARK: - State Queries
    
    /// 是否已選擇卡牌
    var hasSelection: Bool {
        selectedDraftCardIndex != nil
    }
    
    /// 當前選中的卡牌
    var selectedCard: NinjaCard? {
        guard let index = selectedDraftCardIndex, index < myHand.count else { return nil }
        return myHand[index]
    }
}
