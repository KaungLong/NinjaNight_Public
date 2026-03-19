//
//  GameStateHandler.swift
//  NinjaNight
//
//  GameViewModel 拆分 - 負責狀態差分計算與事件分發
//
//  擁有：
//    - GameStateManager（純事件匯流排）
//    - GameStateApplicator（差分計算）
//
//  對外只提供 process() 和 subscribeCounterCardService()
//

import Foundation
import Combine

// MARK: - HandlerContext

/// Handler 所需的上下文資料
/// 由 GameViewModel 提供，Handler 只能讀取
@MainActor
protocol HandlerContext: AnyObject {
    // MARK: - 同步服務
    var syncService: (any GameSessionGateway)? { get }

    // MARK: - 遊戲基本資訊
    var gameId: String { get }
    var playerId: String { get }
    var isHost: Bool { get }

    // MARK: - 遊戲狀態
    var phase: GamePhase { get }
    var subPhase: ActionSubPhase? { get }
    var step: ActionStep? { get }
    var round: Int { get }
    var progress: GameProgress { get }

    // MARK: - 玩家資訊
    var players: [Player] { get }
    var roundParticipantPlayers: [Player] { get }
    var currentPlayer: Player? { get }
    var roundParticipationStates: [String: RoundParticipationState] { get }

    // MARK: - 手牌資訊
    var myHand: [NinjaCard] { get }
    var selectedCardIndices: Set<Int> { get set }
    var playerHonorTokens: [String: Int] { get }
    var canCurrentPlayerSubmit: Bool { get }

    // MARK: - 執行狀態
    var currentExecution: CurrentExecution? { get }
    var pendingInteraction: PendingInteraction? { get set }

    // MARK: - Handler Access
    func getCurrentPhaseHandler() -> (any GamePhaseProtocol)?
    func getSubPhaseHandler(for subPhase: ActionSubPhase) -> ActionSubPhaseHandler?
    func getHandlerForCard(_ card: NinjaCard) -> ActionSubPhaseHandler?
    func makePhaseContext() -> PhaseContext
    func updateExecutionQueueEntry(
        matching execution: CurrentExecution,
        status: ExecutionQueueStatus?,
        targetIds: [String]?,
        targetNames: [String]?,
        note: String?
    ) async
}

// MARK: - HandlerResult

/// Handler 操作結果
enum HandlerResult<T> {
    case success(T)
    case failure(Error)
    case pending(reason: String)
}

// MARK: - StateChangeEvent

/// 狀態變化事件（用於 Handler 間通訊）
struct StateChangeEvent {
    let oldPhase: GamePhase
    let newPhase: GamePhase
    let oldSubPhase: ActionSubPhase?
    let newSubPhase: ActionSubPhase?
    let oldRound: Int
    let newRound: Int

    var phaseChanged: Bool { oldPhase != newPhase }
    var subPhaseChanged: Bool { oldSubPhase != newSubPhase }
    var roundChanged: Bool { oldRound != newRound }
}

// MARK: - GameStateHandlerDelegate

/// GameStateHandler 委派協議
/// 用於通知 ViewModel 狀態變化
@MainActor
protocol GameStateHandlerDelegate: AnyObject {
    func stateHandler(_ handler: GameStateHandler, didReceivePhaseChange event: StateChangeEvent)
    func stateHandler(_ handler: GameStateHandler, shouldResetSelections event: StateChangeEvent)
}

// MARK: - GameStateHandler

/// 遊戲狀態處理器
/// 擁有 GameStateManager（事件匯流排）+ GameStateApplicator（差分計算）
@MainActor
final class GameStateHandler {

    // MARK: - Owned Services

    private let stateManager: GameStateManager
    private let stateApplicator: GameStateApplicator

    // MARK: - Initialization

    init(playerId: String, tokenAwardHandler: HonorTokenAwardHandler) {
        self.stateManager = GameStateManager(playerId: playerId)
        self.stateApplicator = GameStateApplicator(tokenAwardHandler: tokenAwardHandler)
    }

    // MARK: - CounterCardService Wiring

    /// 讓 presentation 層的 counter card sink 訂閱 stateManager 的 Domain 事件
    func subscribeCounterCardService(_ service: any CounterCardEventListening) {
        service.subscribe(
            interactionRequested: stateManager.interactionRequestedPublisher,
            martyrAwardReceived: stateManager.martyrAwardReceivedPublisher
        )
    }

    // MARK: - State Processing

    /// 接收新 Firebase 狀態，發射事件並計算差分結果
    func process(newState: SyncGameState, snapshot: GameStateSnapshot) -> StateApplicationResult {
        stateManager.updateState(newState)
        return stateApplicator.apply(newState: newState, current: snapshot)
    }
}
