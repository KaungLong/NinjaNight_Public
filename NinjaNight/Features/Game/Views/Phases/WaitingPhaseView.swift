//
//  WaitingPhaseView.swift
//  NinjaNight
//
//  等待階段視圖 - 顯示遊戲開始前的等待畫面
//

import SwiftUI

// MARK: - WaitingPhaseView

/// 等待遊戲開始的視圖
struct WaitingPhaseView: View {
    var body: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.7)
                .tint(.white)

            Text("等待遊戲開始...")
                .font(Typography.titleLarge)
                .foregroundColor(.white.opacity(0.78))
                .padding(.top, 20)

            Spacer()
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        WaitingPhaseView()
    }
}
#endif
