//
//  SubmissionOutboxStore.swift
//  NinjaNight
//
//  離線提交佇列儲存（先採用 UserDefaults 輕量持久化）
//

import Foundation

@MainActor
final class SubmissionOutboxStore {
    private let storageKey: String
    private let userDefaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private(set) var items: [SubmissionEnvelope] = []

    init(gameId: String, playerId: String, userDefaults: UserDefaults = .standard) {
        self.storageKey = "submissionOutbox.\(gameId).\(playerId)"
        self.userDefaults = userDefaults
        load()
    }

    var count: Int { items.count }
    var isEmpty: Bool { items.isEmpty }

    func enqueue(_ envelope: SubmissionEnvelope) {
        items.append(envelope)
        persist()
    }

    func peekFirst() -> SubmissionEnvelope? {
        items.first
    }

    func replaceFirst(with envelope: SubmissionEnvelope) {
        guard !items.isEmpty else { return }
        items[0] = envelope
        persist()
    }

    func removeFirst() {
        guard !items.isEmpty else { return }
        items.removeFirst()
        persist()
    }

    func clear() {
        items.removeAll()
        userDefaults.removeObject(forKey: storageKey)
    }

    private func load() {
        guard let data = userDefaults.data(forKey: storageKey) else { return }
        do {
            items = try decoder.decode([SubmissionEnvelope].self, from: data)
        } catch {
            items = []
            Logger.warning("⚠️ [Outbox] Failed to decode cached outbox, resetting: \(error.localizedDescription)")
            userDefaults.removeObject(forKey: storageKey)
        }
    }

    private func persist() {
        do {
            let data = try encoder.encode(items)
            userDefaults.set(data, forKey: storageKey)
        } catch {
            Logger.error("❌ [Outbox] Failed to persist outbox: \(error)")
        }
    }
}
