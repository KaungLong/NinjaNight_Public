//
//  GameSubmission.swift
//  NinjaNight
//
//  玩家提交型別 + 提交資料 + 提交類型
//

import Foundation

// MARK: - SubmissionType

nonisolated enum SubmissionType: String, Codable, Sendable {
    case draftSelection
    case actionSelection
    case cardSelection
    case targetSelection
    case confirmation
    case skip
    case killDecision
    case reaction
}

// MARK: - GameSubmission

nonisolated struct GameSubmission: Codable, Sendable, Equatable {
    let id: String
    let playerId: String
    let type: SubmissionType
    let data: SubmissionData
    let timestamp: TimeInterval

    init(
        id: String = UUID().uuidString,
        playerId: String,
        type: SubmissionType,
        data: SubmissionData
    ) {
        self.id = id
        self.playerId = playerId
        self.type = type
        self.data = data
        self.timestamp = Date().timeIntervalSince1970
    }
}

// MARK: - SubmissionData

nonisolated enum SubmissionData: Sendable, Equatable {
    case draft(DraftData)
    case action(ActionData)
    case cardSelection(CardSelectionData)
    case target(TargetData)
    case confirm(confirmed: Bool)
    case skip
    case killDecision(KillDecisionData)
    case reaction(ReactionData)

    struct ReactionData: Codable, Sendable, Equatable {
        let interactionId: String
        let accept: Bool
        let data: [String: String]?
    }

    struct KillDecisionData: Codable, Sendable, Equatable {
        let shouldKill: Bool
        let targetId: String
    }

    struct DraftData: Codable, Sendable, Equatable {
        let round: Int
        let keptCardIndex: Int
        let keptCard: CardInfo

        struct CardInfo: Codable, Sendable, Equatable {
            let type: String
            let number: Int
        }
    }

    struct ActionData: Codable, Sendable, Equatable {
        let selectedCards: [CardInfo]

        struct CardInfo: Codable, Sendable, Equatable {
            let type: String
            let number: Int
        }
    }

    struct CardSelectionData: Sendable, Equatable {
        let cards: [NinjaCard]
        let skipped: Bool

        init(cards: [NinjaCard], skipped: Bool) {
            self.cards = cards
            self.skipped = skipped
        }
    }

    struct TargetData: Codable, Sendable, Equatable {
        let targetIds: [String]
    }
}

// MARK: - CardSelectionData Codable

extension SubmissionData.CardSelectionData: Codable {
    private enum CodingKeys: String, CodingKey {
        case cards
        case skipped
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.cards = try container.decodeIfPresent([NinjaCard].self, forKey: .cards) ?? []
        self.skipped = try container.decode(Bool.self, forKey: .skipped)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(cards, forKey: .cards)
        try container.encode(skipped, forKey: .skipped)
    }
}

// MARK: - SubmissionData Codable

extension SubmissionData: Codable {
    private enum CodingKeys: String, CodingKey {
        case draft, action, cardSelection, target, confirm, skip, killDecision, reaction
    }

    private enum ConfirmKeys: String, CodingKey {
        case confirmed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let draftData = try container.decodeIfPresent(DraftData.self, forKey: .draft) {
            self = .draft(draftData)
        } else if let actionData = try container.decodeIfPresent(ActionData.self, forKey: .action) {
            self = .action(actionData)
        } else if let cardSelectionData = try container.decodeIfPresent(CardSelectionData.self, forKey: .cardSelection) {
            self = .cardSelection(cardSelectionData)
        } else if let targetData = try container.decodeIfPresent(TargetData.self, forKey: .target) {
            self = .target(targetData)
        } else if let killData = try container.decodeIfPresent(KillDecisionData.self, forKey: .killDecision) {
            self = .killDecision(killData)
        } else if let reactionData = try container.decodeIfPresent(ReactionData.self, forKey: .reaction) {
            self = .reaction(reactionData)
        } else if container.contains(.confirm) {
            let confirmContainer = try container.nestedContainer(keyedBy: ConfirmKeys.self, forKey: .confirm)
            let confirmed = try confirmContainer.decode(Bool.self, forKey: .confirmed)
            self = .confirm(confirmed: confirmed)
        } else if container.contains(.skip) {
            self = .skip
        } else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Unable to decode SubmissionData"
                )
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .draft(let data):
            try container.encode(data, forKey: .draft)
        case .action(let data):
            try container.encode(data, forKey: .action)
        case .cardSelection(let data):
            try container.encode(data, forKey: .cardSelection)
        case .target(let data):
            try container.encode(data, forKey: .target)
        case .killDecision(let data):
            try container.encode(data, forKey: .killDecision)
        case .reaction(let data):
            try container.encode(data, forKey: .reaction)
        case .confirm(let confirmed):
            var confirmContainer = container.nestedContainer(keyedBy: ConfirmKeys.self, forKey: .confirm)
            try confirmContainer.encode(confirmed, forKey: .confirmed)
        case .skip:
            try container.encodeNil(forKey: .skip)
        }
    }
}
