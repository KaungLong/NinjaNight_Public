//
//  ConfirmButtonSection.swift
//  NinjaNight
//
//  行動階段 - 按鈕區域
//

import SwiftUI

// MARK: - ConfirmButtonSection

/// 行動階段的按鈕區域
/// 封裝所有行動按鈕邏輯
struct ConfirmButtonSection: View {
    @ObservedObject var viewModel: GameViewModel
    
    /// 是否有可用的牌
    private var hasAvailableCards: Bool {
        guard let subPhase = viewModel.subPhase else { return false }
        return viewModel.myHand.contains { $0.type == subPhase.cardType }
    }
    
    var body: some View {
        VStack(spacing: 8) {
            switch viewModel.step {
            case .cardSelection:
                cardSelectionButtons
            case .execution:
                executionButtonsPlaceholder
            case .draft1, .draft2:
                EmptyView()
            case nil:
                waitingIndicator
            }
        }
        .padding(.horizontal, 12)
        .frame(maxHeight: .infinity, alignment: .center)
    }
    
    // MARK: - 選牌階段按鈕
    
    @ViewBuilder
    private var cardSelectionButtons: some View {
        if viewModel.needsMyAction {
            // 確認出牌按鈕
            if hasAvailableCards {
                ActionButton(
                    title: "確認",
                    icon: "checkmark.circle.fill",
                    style: viewModel.selectedCardIndices.isEmpty ? .disabled : .primary,
                    action: { /* 由父視圖處理 */ }
                )
                .disabled(viewModel.selectedCardIndices.isEmpty)
            }
            
            // 跳過按鈕
            ActionButton(
                title: hasAvailableCards ? "跳過" : "跳過階段",
                icon: hasAvailableCards ? "xmark.circle" : "arrow.right.circle.fill",
                style: hasAvailableCards ? .secondary : .info,
                action: { /* 由父視圖處理 */ }
            )
        } else {
            waitingIndicator
        }
    }
    
    // MARK: - 執行階段按鈕（暫由父視圖處理）
    
    @ViewBuilder
    private var executionButtonsPlaceholder: some View {
        // 執行階段按鈕邏輯複雜，暫保留在 ActionPhaseView
        waitingIndicator
    }
    
    // MARK: - 等待指示
    
    private var waitingIndicator: some View {
        VStack(spacing: 4) {
            ProgressView()
                .tint(.white)
            Text("等待中...")
                .font(.caption)
                .foregroundColor(.white.opacity(0.6))
        }
    }
}

// MARK: - ActionButton

/// 統一的行動按鈕元件
struct ActionButton: View {
    let title: String
    let icon: String
    let style: ActionButtonStyle
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.subheadline.bold())
            .foregroundColor(style.foregroundColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(style.backgroundColor)
            .cornerRadius(10)
        }
    }
}

// MARK: - ActionButtonStyle

/// 按鈕樣式
enum ActionButtonStyle {
    case primary    // 主要按鈕（黃色）
    case secondary  // 次要按鈕（灰色）
    case danger     // 危險按鈕（紅色）
    case info       // 資訊按鈕（藍色）
    case disabled   // 禁用按鈕
    
    var backgroundColor: Color {
        switch self {
        case .primary: return .yellow
        case .secondary: return .gray.opacity(0.4)
        case .danger: return .red.opacity(0.8)
        case .info: return .blue.opacity(0.6)
        case .disabled: return .gray
        }
    }
    
    var foregroundColor: Color {
        switch self {
        case .primary: return .black
        case .secondary: return .white.opacity(0.8)
        case .danger: return .white
        case .info: return .white
        case .disabled: return .white.opacity(0.5)
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 20) {
            Text("ConfirmButtonSection Preview")
                .foregroundColor(.white)
            
            VStack(spacing: 8) {
                ActionButton(
                    title: "確認",
                    icon: "checkmark.circle.fill",
                    style: .primary,
                    action: {}
                )
                
                ActionButton(
                    title: "跳過",
                    icon: "xmark.circle",
                    style: .secondary,
                    action: {}
                )
                
                ActionButton(
                    title: "擊殺",
                    icon: "flame.fill",
                    style: .danger,
                    action: {}
                )
            }
            .padding(.horizontal, 20)
        }
    }
}
#endif
