//
//  GameProgress.swift
//  NinjaNight
//
//  遊戲進度追蹤
//

import Foundation

// MARK: - GameProgress

nonisolated struct GameProgress: Codable, Sendable, Equatable {
    var required: [String]
    var completed: [String]

    var waiting: [String] { required.filter { !completed.contains($0) } }
    var isRequiredEmpty: Bool { required.isEmpty }
    var isAllCompleted: Bool {
        guard !required.isEmpty else { return true }
        return required.allSatisfy { completed.contains($0) }
    }
    var completionPercentage: Double {
        guard !required.isEmpty else { return 0.0 }
        return Double(completed.count) / Double(required.count)
    }

    init(required: [String] = [], completed: [String] = []) {
        self.required = required
        self.completed = completed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.required = (try? container.decode([String].self, forKey: .required)) ?? []
        self.completed = (try? container.decode([String].self, forKey: .completed)) ?? []
    }

    mutating func markCompleted(_ playerId: String) {
        if !completed.contains(playerId) {
            completed.append(playerId)
        }
    }

    mutating func reset(required: [String]) {
        self.required = required
        self.completed = []
    }

    // MARK: - Convenience Factories

    static func requiring(_ playerId: String) -> GameProgress {
        GameProgress(required: [playerId], completed: [])
    }

    static func requiring(_ playerIds: [String]) -> GameProgress {
        GameProgress(required: playerIds, completed: [])
    }

    static func requiringAll(_ players: [Player]) -> GameProgress {
        GameProgress(required: players.map { $0.id }, completed: [])
    }

    static func alreadyCompleted(_ playerId: String) -> GameProgress {
        GameProgress(required: [playerId], completed: [playerId])
    }
}
