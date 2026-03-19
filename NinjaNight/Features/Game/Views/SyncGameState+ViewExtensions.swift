//
//  SyncGameState+ViewExtensions.swift
//  NinjaNight
//
//  View-layer extensions for Domain types.
//  SwiftUI/UIKit dependencies belong here, not in Domain entities.
//

import SwiftUI

// MARK: - PlayerFaction + SwiftUI

extension PlayerFaction {
    var factionColor: Color {
        switch type {
        case "lotus": return Theme.lotusColor
        case "crane": return Theme.craneColor
        case "ronin": return Theme.roninColor
        default: return .gray
        }
    }
}

// MARK: - ActionSubPhase + SwiftUI

extension ActionSubPhase {
    var themeColor: Color {
        switch self {
        case .spy: return Color(hex: "#3498DB")
        case .hermit: return Color(hex: "#27AE60")
        case .trickster: return Color(hex: "#E67E22")
        case .blindAssassin: return Color(hex: "#E74C3C")
        case .jonin: return Color(hex: "#F39C12")
        }
    }
}

// MARK: - NinjaCardType + SwiftUI

extension NinjaCardType {
    var themeColor: Color {
        switch self {
        case .spy: return Color(hex: "#3498DB")
        case .hermit: return Color(hex: "#27AE60")
        case .trickster: return Color(hex: "#E67E22")
        case .blindAssassin: return Color(hex: "#E74C3C")
        case .jonin: return Color(hex: "#F39C12")
        case .mastermind: return Color(hex: "#9B59B6")
        case .martyr: return Color(hex: "#1ABC9C")
        case .reflector: return Color(hex: "#8E44AD")
        }
    }

    var cardSceneGradient: [Color] {
        switch self {
        case .spy:
            return [Color(hex: "#0F2F4D"), Color(hex: "#236BA6"), Color(hex: "#6DB6E6")]
        case .hermit:
            return [Color(hex: "#113923"), Color(hex: "#2E8756"), Color(hex: "#8DCFA7")]
        case .trickster:
            return [Color(hex: "#4A240A"), Color(hex: "#B55C17"), Color(hex: "#F0A04E")]
        case .blindAssassin:
            return [Color(hex: "#4A1214"), Color(hex: "#B53638"), Color(hex: "#F07A70")]
        case .jonin:
            return [Color(hex: "#4E3B08"), Color(hex: "#B88417"), Color(hex: "#F0C75A")]
        case .mastermind:
            return [Color(hex: "#26183E"), Color(hex: "#6A47A0"), Color(hex: "#B396D9")]
        case .martyr:
            return [Color(hex: "#48152F"), Color(hex: "#B03573"), Color(hex: "#EA82B1")]
        case .reflector:
            return [Color(hex: "#153846"), Color(hex: "#2B7A96"), Color(hex: "#7EC5DB")]
        }
    }
}
