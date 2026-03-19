//
//  PublicPlayerData.swift
//  NinjaNight
//
//  玩家公開資料 + 殉道者獎勵通知
//

import Foundation

// MARK: - MartyrTokenAward

/// 殉道者獲得榮譽標記通知
nonisolated struct MartyrTokenAward: Codable, Sendable, Equatable {
    let playerId: String
    let playerName: String
    let token: HonorToken
    let attackerId: String
    let attackerName: String
}

// MARK: - PublicPlayerData

/// 玩家公開資料（所有玩家可見）
/// 儲存在 /games/{gameId}/publicPlayers/{playerId}
nonisolated struct PublicPlayerData: Codable, Sendable, Equatable {
    let playerId: String
    var handCount: Int
    var isAlive: Bool
    var isFactionRevealed: Bool
    var revealedFaction: String?
    var revealedFactionNumber: Int?

    // 🔧 榮譽標記資料正規化：單一資料來源
    var honorTokens: [HonorToken]

    // 百變者目標標記
    var shapeshifterTargeted: Bool

    var honorTokenCount: Int { honorTokens.count }
    var honorScore: Int { honorTokens.reduce(0) { $0 + $1.value.rawValue } }

    enum CodingKeys: String, CodingKey {
        case playerId, handCount, isAlive, isFactionRevealed
        case revealedFaction, revealedFactionNumber, honorTokens
        case shapeshifterTargeted
    }

    init(
        playerId: String,
        handCount: Int = 2,
        isAlive: Bool = true,
        isFactionRevealed: Bool = false,
        revealedFaction: String? = nil,
        revealedFactionNumber: Int? = nil,
        honorTokens: [HonorToken] = [],
        shapeshifterTargeted: Bool = false
    ) {
        self.playerId = playerId
        self.handCount = handCount
        self.isAlive = isAlive
        self.isFactionRevealed = isFactionRevealed
        self.revealedFaction = revealedFaction
        self.revealedFactionNumber = revealedFactionNumber
        self.honorTokens = honorTokens
        self.shapeshifterTargeted = shapeshifterTargeted
    }

    /// 向後兼容的初始化器（從舊資料格式）
    init(
        playerId: String,
        handCount: Int = 2,
        isAlive: Bool = true,
        isFactionRevealed: Bool = false,
        revealedFaction: String? = nil,
        revealedFactionNumber: Int? = nil,
        honorTokenCount: Int,
        honorScore: Int
    ) {
        self.playerId = playerId
        self.handCount = handCount
        self.isAlive = isAlive
        self.isFactionRevealed = isFactionRevealed
        self.revealedFaction = revealedFaction
        self.revealedFactionNumber = revealedFactionNumber
        self.honorTokens = []
        self.shapeshifterTargeted = false
    }

    // MARK: - Firebase Parsing Helper

    /// 從 Firebase Dictionary 安全解析 PublicPlayerData
    static func from(playerId: String, dict: [String: Any]) -> PublicPlayerData? {
        var tokens: [HonorToken] = []

        if let tokensRaw = dict["honorTokens"] {
            DomainLog.game("🔍 [from] \(playerId) honorTokens raw type: \(type(of: tokensRaw)), value: \(tokensRaw)")

            if let tokensArray = tokensRaw as? [[String: Any]] {
                for tokenData in tokensArray {
                    if let data = try? JSONSerialization.data(withJSONObject: tokenData),
                       let token = try? JSONDecoder().decode(HonorToken.self, from: data) {
                        tokens.append(token)
                    }
                }
                DomainLog.game("🔍 [from] \(playerId) parsed \(tokens.count) tokens from array")
            } else if let tokensArray = tokensRaw as? [Any] {
                DomainLog.game("🔍 [from] \(playerId) honorTokens is [Any] with \(tokensArray.count) elements")
                for tokenData in tokensArray {
                    if let tokenDict = tokenData as? [String: Any],
                       let data = try? JSONSerialization.data(withJSONObject: tokenDict),
                       let token = try? JSONDecoder().decode(HonorToken.self, from: data) {
                        tokens.append(token)
                    }
                }
                DomainLog.game("🔍 [from] \(playerId) parsed \(tokens.count) tokens from [Any]")
            } else {
                DomainLog.warning("⚠️ [from] \(playerId) honorTokens exists but unrecognized type: \(type(of: tokensRaw))")
            }
        }

        return PublicPlayerData(
            playerId: playerId,
            handCount: dict["handCount"] as? Int ?? 0,
            isAlive: dict["isAlive"] as? Bool ?? true,
            isFactionRevealed: dict["isFactionRevealed"] as? Bool ?? false,
            revealedFaction: dict["revealedFaction"] as? String,
            revealedFactionNumber: dict["revealedFactionNumber"] as? Int,
            honorTokens: tokens,
            shapeshifterTargeted: dict["shapeshifterTargeted"] as? Bool ?? false
        )
    }
}
