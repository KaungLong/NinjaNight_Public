//
//  NNButton.swift
//  NinjaNight
//
//  統一按鈕元件
//  Primary(蓮花) / Secondary(仙鶴) / Danger(紅眼) / Ghost
//

import SwiftUI

// MARK: - Button Style

enum NNButtonStyle {
    case primary      // 蓮花色 — 主要行動
    case secondary    // 仙鶴色 — 次要行動
    case danger       // 紅眼色 — 危險行動
    case ghost        // 透明 — 輔助行動
    case faction(Faction)  // 陣營色 — 陣營相關按鈕
    
    var backgroundColor: Color {
        switch self {
        case .primary: return Theme.lotusColor
        case .secondary: return Theme.craneColor
        case .danger: return Theme.accentWarm
        case .ghost: return .clear
        case .faction(let faction): return Theme.color(for: faction)
        }
    }
    
    var foregroundColor: Color {
        switch self {
        case .ghost: return Theme.accent
        default: return .white
        }
    }
    
    var borderColor: Color? {
        switch self {
        case .ghost: return Theme.craneColor.opacity(0.3)
        default: return nil
        }
    }
}

// MARK: - NNButton

struct NNButton: View {
    
    // MARK: - Properties
    
    let title: String
    let style: NNButtonStyle
    let icon: String?
    let isLoading: Bool
    let isDisabled: Bool
    let action: () -> Void
    
    private enum Constants {
        static let height: CGFloat = 52
        static let cornerRadius: CGFloat = 14
        static let iconSize: CGFloat = 18
        static let pressedScale: CGFloat = 0.97
    }
    
    // MARK: - Init
    
    init(
        _ title: String,
        style: NNButtonStyle = .primary,
        icon: String? = nil,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.style = style
        self.icon = icon
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.action = action
    }
    
    // MARK: - Body
    
    var body: some View {
        Button(action: {
            if !isLoading && !isDisabled {
                let generator = UIImpactFeedbackGenerator(style: .medium)
                generator.impactOccurred()
                action()
            }
        }) {
            HStack(spacing: Spacing.xs) {
                if isLoading {
                    ProgressView()
                        .tint(style.foregroundColor)
                } else {
                    if let icon = icon {
                        Image(systemName: icon)
                            .font(.system(size: Constants.iconSize, weight: .semibold))
                    }
                    Text(title)
                        .font(Typography.titleSmall)
                        .fontWeight(.semibold)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: Constants.height)
            .foregroundStyle(style.foregroundColor)
            .background(
                RoundedRectangle(cornerRadius: Constants.cornerRadius)
                    .fill(isDisabled ? Theme.roninColor : style.backgroundColor)
            )
            .overlay {
                if let borderColor = style.borderColor, !isDisabled {
                    RoundedRectangle(cornerRadius: Constants.cornerRadius)
                        .stroke(borderColor, lineWidth: 1)
                }
            }
        }
        .disabled(isDisabled || isLoading)
        .buttonStyle(NNButtonPressStyle())
    }
}

// MARK: - Press Animation

private struct NNButtonPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeInOut(duration: Theme.animationFast), value: configuration.isPressed)
    }
}

// MARK: - Compact Button (小按鈕)

struct NNCompactButton: View {
    
    let title: String
    let style: NNButtonStyle
    let icon: String?
    let action: () -> Void
    
    private enum Constants {
        static let height: CGFloat = 40
        static let cornerRadius: CGFloat = 10
    }
    
    init(
        _ title: String,
        style: NNButtonStyle = .primary,
        icon: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.style = style
        self.icon = icon
        self.action = action
    }
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xxs) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(title)
                    .font(Typography.labelLarge)
                    .fontWeight(.semibold)
            }
            .padding(.horizontal, Spacing.md)
            .frame(height: Constants.height)
            .foregroundStyle(style.foregroundColor)
            .background(
                RoundedRectangle(cornerRadius: Constants.cornerRadius)
                    .fill(style.backgroundColor)
            )
        }
        .buttonStyle(NNButtonPressStyle())
    }
}
