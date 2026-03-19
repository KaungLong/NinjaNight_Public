//
//  HonorTokenOverlay.swift
//  NinjaNight
//
//  榮譽標記獲得 Overlay - 顯示獲得標記的動畫
//

import SwiftUI

// MARK: - HonorTokenOverlay

/// 榮譽標記獲得 Overlay
/// 顯示玩家獲得榮譽標記時的動畫效果
struct HonorTokenOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    
    var body: some View {
        if !viewModel.pendingTokenAwardEvents.isEmpty {
            HonorTokenReceivedView(
                events: viewModel.pendingTokenAwardEvents,
                mode: .overlay,
                onDismiss: {
                    viewModel.dismissTokenAwardOverlay()
                }
            )
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        Text("HonorTokenOverlay Preview")
            .foregroundColor(.white)
    }
}
#endif
