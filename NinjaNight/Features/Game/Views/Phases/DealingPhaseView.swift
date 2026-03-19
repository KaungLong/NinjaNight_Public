//
//  DealingPhaseView.swift
//  NinjaNight
//
//  發牌階段視圖 - 顯示發牌動畫
//

import SwiftUI

// MARK: - DealingPhaseView

/// 發牌階段的視圖
struct DealingPhaseView: View {
    var body: some View {
        VStack {
            Spacer()
            Image(systemName: "rectangle.stack.fill")
                .font(.system(size: 60))
                .foregroundColor(.yellow)
            Text("正在發牌...")
                .foregroundColor(.white)
                .font(.title2)
                .padding(.top, 16)
            Spacer()
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        DealingPhaseView()
    }
}
#endif
