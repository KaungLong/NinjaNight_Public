//
//  Theme.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - Theme

/// NinjaNight 配色系統
/// 取自 App Icon：月夜忍者、櫻花、刀刃
enum Theme {
    
    // MARK: - Background (夜空漸層)
    
    static let backgroundPrimary = Color(hex: "#0F0F1A")    // 深夜
    static let backgroundSecondary = Color(hex: "#1A1A2E")  // 夜空
    static let backgroundTertiary = Color(hex: "#252542")   // 紫夜
    
    // MARK: - Faction (陣營色)
    
    /// 取自 Icon 元素
    static let lotusColor = Color(hex: "#E85A71")   // 櫻花粉紅 (蓮花派)
    static let craneColor = Color(hex: "#4A90D9")   // 月光藍 (仙鶴派)
    static let roninColor = Color(hex: "#6B6B7D")   // 暗夜灰 (浪人)
    
    // MARK: - Accent
    
    static let accent = Color(hex: "#C9E4FF")       // 月光白 - 刀刃反光
    static let accentWarm = Color(hex: "#FF6B6B")   // 紅眼 - 警告/殺意
    
    // MARK: - Ninja Card Colors (忍者牌色)
    
    static let martyrColor = Color(hex: "#E91E63")       // 殉道者 - 粉紅
    static let reflectorColor = Color(hex: "#00BCD4")    // 還施僧 - 青色
    static let mastermindColor = Color(hex: "#9B59B6")   // 首腦 - 紫色
    static let tricksterColor = Color(hex: "#FF9800")    // 騙徒 - 琥珀橘
    static let honorTokenColor = Color(hex: "#FFD700")   // 榮譽標記 - 金色
    
    // MARK: - Semantic
    
    static let success = Color(hex: "#5CB85C")      // 綠
    static let error = Color(hex: "#FF6B6B")        // 紅眼色
    static let warning = Color(hex: "#F0AD4E")      // 琥珀
    static let info = craneColor
    
    // MARK: - Text (高對比)
    
    static let textPrimary = Color(hex: "#F0F0F5")      // 月白 - 對比 15:1
    static let textSecondary = Color(hex: "#A0A0B0")    // 銀灰 - 對比 7:1
    static let textTertiary = Color(hex: "#606075")     // 暗灰 - 對比 4.5:1
    
    // MARK: - Legacy Compatibility
    
    static let primary = lotusColor
    static let secondary = craneColor
    static let background = backgroundPrimary
    static let secondaryBackground = backgroundSecondary
    static let tertiaryBackground = backgroundTertiary
    static let textDisabled = textTertiary
    
    // MARK: - Card
    
    static let cardBackground = backgroundSecondary
    static let cardBorder = Color(hex: "#4A90D9").opacity(0.15)  // 月光邊框
    static let cardShadow = Color.black.opacity(0.3)
    
    // MARK: - Animation
    
    static let animationFast: Double = 0.15
    static let animationNormal: Double = 0.25
    static let animationSlow: Double = 0.4
    
    static let springAnimation = Animation.spring(
        response: 0.35,
        dampingFraction: 0.7
    )
    
    static let flipAnimation = Animation.spring(
        response: 0.5,
        dampingFraction: 0.7
    )
}

// MARK: - Faction Color

extension Theme {
    static func color(for faction: Faction) -> Color {
        switch faction {
        case .lotus: return lotusColor
        case .crane: return craneColor
        case .ronin: return roninColor
        }
    }
}

// MARK: - Card Visual Tokens

extension Theme {
    enum CardVisual {
        enum Ninja {
            static let frameDark = Color(hex: "#111317")
            static let frameMid = Color(hex: "#1A1E24")
            static let baseDark = frameDark
            static let baseMid = frameMid
            static let edgeAccent = Color(hex: "#2A2D34")
            static let symbol = Color(hex: "#F8F0E9")
            static let ink = Color(hex: "#141414")

            static let activeSkyTop = Color(hex: "#2D0E12")
            static let activeSkyMid = Color(hex: "#7A1F23")
            static let activeSkyBottom = Color(hex: "#C04A36")

            static let specialSkyTop = Color(hex: "#1A2438")
            static let specialSkyMid = Color(hex: "#4F6587")
            static let specialSkyBottom = Color(hex: "#A2B6D7")

            static let moonGlow = Color(hex: "#F7D8B6")
            static let paper = Color(hex: "#F3F0EA")
            static let paperShadow = Color(hex: "#D8D4CC")
            static let numberBadge = Color(hex: "#B63B34")
            static let markerBadge = Color(hex: "#4D72AA")
        }

        enum Faction {
            static let frameDark = Color(hex: "#17202D")
            static let frameMid = Color(hex: "#222A36")
            static let baseDark = frameDark
            static let baseMid = frameMid
            static let edgeAccent = Color(hex: "#E7EDF5")
            static let symbol = Color(hex: "#F7FAFF")
            static let ink = Color(hex: "#232323")

            static let lotusSkyTop = Color(hex: "#D9F1FF")
            static let lotusSkyMid = Color(hex: "#7AC4F7")
            static let lotusSkyBottom = Color(hex: "#2E79B8")

            static let craneSkyTop = Color(hex: "#FDE3E1")
            static let craneSkyMid = Color(hex: "#F39A92")
            static let craneSkyBottom = Color(hex: "#BE4740")

            static let roninSkyTop = Color(hex: "#EEE3FD")
            static let roninSkyMid = Color(hex: "#B28AD8")
            static let roninSkyBottom = Color(hex: "#6E4E9E")

            static let templeStone = Color(hex: "#E8EBEF")
            static let templeShadow = Color(hex: "#B7C0CC")
            static let waveBlue = Color(hex: "#2B72B6")
            static let waveRed = Color(hex: "#B84A43")
            static let wavePurple = Color(hex: "#6E4E9E")
        }
    }
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
