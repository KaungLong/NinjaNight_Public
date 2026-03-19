//
//  GameObserverUseCase.swift
//  NinjaNight
//
//  Firebase 串流的統一訂閱出口。
//  職責：持有 syncService，將純轉發 stream 統一暴露給 ViewModel。
//  不包含：progress 的 Host 反應邏輯、presence 的容錯邏輯、publicPlayers 的 UI 派生計算。
//

import Foundation

// MARK: - Events

/// UseCase 向外發出的事件
enum GameObserverEvent {
    case stateChanged(SyncGameState)
    case progressChanged(GameProgress)
    case handChanged([NinjaCard])
    case executionQueueChanged([ExecutionQueueEntry])
    case logAppended(GameLogEntry)
    case outboxCountChanged(Int)
}

// MARK: - Protocol

protocol GameObserverUseCaseProtocol: AnyObject {
    /// 啟動所有訂閱，透過 handler 回呼事件
    func start(handler: @escaping @MainActor (GameObserverEvent) -> Void)
    /// 停止所有訂閱
    func stop()
}

// MARK: - Implementation

final class GameObserverUseCase: GameObserverUseCaseProtocol {

    private let syncService: any GameSyncServiceProtocol
    private var tasks: [Task<Void, Never>] = []

    /// progress 去重：與 VM 中原有的 lastProgressSignature 邏輯一致
    private var lastProgressSignature: GameProgress?

    init(syncService: any GameSyncServiceProtocol) {
        self.syncService = syncService
    }

    func start(handler: @escaping @MainActor (GameObserverEvent) -> Void) {
        stop() // 防止重複啟動

        tasks = [
            observeState(handler: handler),
            observeProgress(handler: handler),
            observeHand(handler: handler),
            observeExecutionQueue(handler: handler),
            observeLogs(handler: handler),
            observeOutboxCount(handler: handler),
        ]
    }

    func stop() {
        tasks.forEach { $0.cancel() }
        tasks.removeAll()
        lastProgressSignature = nil
    }

    // MARK: - Private

    private func observeState(handler: @escaping @MainActor (GameObserverEvent) -> Void) -> Task<Void, Never> {
        Task {
            for await state in syncService.stateStream {
                guard !Task.isCancelled else { return }
                await handler(.stateChanged(state))
            }
        }
    }

    private func observeProgress(handler: @escaping @MainActor (GameObserverEvent) -> Void) -> Task<Void, Never> {
        Task {
            for await progress in syncService.progressStream {
                guard !Task.isCancelled else { return }
                // 去重：同一 progress 狀態只向外發送一次
                guard progress != lastProgressSignature else {
                    DomainLog.game("📊 Progress dedup: skipping duplicate event")
                    continue
                }
                lastProgressSignature = progress
                await handler(.progressChanged(progress))
            }
        }
    }

    private func observeHand(handler: @escaping @MainActor (GameObserverEvent) -> Void) -> Task<Void, Never> {
        Task {
            for await hand in syncService.handStream {
                guard !Task.isCancelled else { return }
                await handler(.handChanged(hand))
            }
        }
    }

    private func observeExecutionQueue(handler: @escaping @MainActor (GameObserverEvent) -> Void) -> Task<Void, Never> {
        Task {
            for await entries in syncService.executionQueueStream {
                guard !Task.isCancelled else { return }
                await handler(.executionQueueChanged(entries))
            }
        }
    }

    private func observeLogs(handler: @escaping @MainActor (GameObserverEvent) -> Void) -> Task<Void, Never> {
        Task {
            for await entry in syncService.logsStream {
                guard !Task.isCancelled else { return }
                await handler(.logAppended(entry))
            }
        }
    }

    private func observeOutboxCount(handler: @escaping @MainActor (GameObserverEvent) -> Void) -> Task<Void, Never> {
        Task {
            for await count in syncService.outboxCountStream {
                guard !Task.isCancelled else { return }
                await handler(.outboxCountChanged(count))
            }
        }
    }
}
