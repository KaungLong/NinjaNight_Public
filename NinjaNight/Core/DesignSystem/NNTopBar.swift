//
//  NNTopBar.swift
//  NinjaNight
//
//  統一頂部導航列
//  左：返回/退出、中：標題、右：工具按鈕
//

import SwiftUI

// MARK: - Constants

private enum NNTopBarConstants {
    static let height: CGFloat = 62
    static let iconSize: CGFloat = 22
}

// MARK: - NNTopBar

/// 統一頂部導航列
///
/// 用法：
/// ```swift
/// NNTopBar(
///     title: "行動階段",
///     leadingAction: .back { dismiss() },
///     trailingContent: { TokenBadge(score: 10) }
/// )
/// ```
struct NNTopBar<TrailingContent: View>: View {
    
    // MARK: - Properties
    
    let title: String
    let subtitle: String?
    let leadingAction: LeadingAction?
    let trailingContent: TrailingContent
    
    // MARK: - Leading Action
    
    enum LeadingAction {
        case back(() -> Void)
        case close(() -> Void)
        
        var iconName: String {
            switch self {
            case .back: return "chevron.left"
            case .close: return "xmark.circle.fill"
            }
        }
        
        var action: () -> Void {
            switch self {
            case .back(let action), .close(let action):
                return action
            }
        }
    }
    
    // MARK: - Init
    
    init(
        title: String,
        subtitle: String? = nil,
        leadingAction: LeadingAction? = nil,
        @ViewBuilder trailingContent: () -> TrailingContent = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.leadingAction = leadingAction
        self.trailingContent = trailingContent()
    }
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            HStack(spacing: Spacing.sm) {
                // 左側
                if let leadingAction = leadingAction {
                    Button(action: leadingAction.action) {
                        Image(systemName: leadingAction.iconName)
                            .font(.system(size: NNTopBarConstants.iconSize, weight: .medium))
                            .foregroundStyle(Theme.accent.opacity(0.7))
                            .frame(width: 44, height: 44)
                    }
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }

                Spacer(minLength: 0)

                // 右側
                trailingContent
                    .frame(minWidth: 44, alignment: .trailing)
            }

            // 中間（永遠相對整個 TopBar 置中）
            VStack(spacing: 2) {
                Text(title)
                    .font(Typography.titleLarge)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
                    .truncationMode(.tail)
                
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(Typography.captionLarge)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 56)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(height: NNTopBarConstants.height)
        .padding(.horizontal, Spacing.sm)
        .background(
            Theme.backgroundPrimary
                .ignoresSafeArea(edges: .top)
        )
    }
}

// MARK: - Phase Transition

/// 階段過渡動畫 View Modifier
struct PhaseTransitionModifier: ViewModifier {
    let phase: String
    
    func body(content: Content) -> some View {
        content
            .id(phase)
            .transition(
                .asymmetric(
                    insertion: .opacity.combined(with: .move(edge: .trailing)),
                    removal: .opacity.combined(with: .move(edge: .leading))
                )
            )
            .animation(.easeInOut(duration: Theme.animationNormal), value: phase)
    }
}

extension View {
    /// 套用階段過渡動畫
    func phaseTransition(phase: String) -> some View {
        self.modifier(PhaseTransitionModifier(phase: phase))
    }
}
