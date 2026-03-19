//
//  VictoryCheckPopup.swift
//  NinjaNight
//
//  勝利檢查彈窗
//  在計分階段後顯示，決定是否進入下一局或結束遊戲
//

import SwiftUI

// MARK: - VictoryCheckPopup

/// 勝利檢查彈窗
/// - 如果有勝利者：顯示勝利者名單，並進入最終勝利畫面
/// - 如果無勝利者：顯示提示，並準備進入下一局
struct VictoryCheckPopup: View {
    
    // MARK: - Properties
    
    let hasWinner: Bool
    let winnerNames: [String]
    @Binding var countdown: Int
    let onComplete: () -> Void
    @State private var timer: Timer?
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            // 背景遮罩
            Color.black.opacity(0.85)
                .ignoresSafeArea()
            
            VStack(spacing: 30) {
                // 圖示和標題
                headerView
                
                // 主要內容
                contentView
                
                // 倒數計時
                countdownView
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color(hex: "#1A0F2E"))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(borderColor, lineWidth: 2)
                    )
                    .shadow(color: shadowColor.opacity(0.5), radius: 20)
            )
            .padding(.horizontal, 24)
        }
        .onAppear {
            startTimer()
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
    }
    
    // MARK: - Components
    
    private var headerView: some View {
        VStack(spacing: 16) {
            Group {
                if hasWinner {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(headerGradient)
                        .symbolEffect(.pulse)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 60))
                        .foregroundStyle(headerGradient)
                        .symbolEffect(.rotate)
                }
            }
            
            Text(hasWinner ? "遊戲結束" : "準備下一局")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(headerGradient)
        }
    }
    
    private var contentView: some View {
        VStack(spacing: 12) {
            if hasWinner {
                Text("勝利者誕生！")
                    .font(.title3)
                    .fontWeight(.medium)
                    .foregroundStyle(.white)
                
                VStack(spacing: 8) {
                    ForEach(winnerNames, id: \.self) { name in
                        Text(name)
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(.yellow)
                    }
                }
                .padding()
                .background(Color.yellow.opacity(0.1))
                .cornerRadius(12)
                
            } else {
                Text("尚無人達成 10 分")
                    .font(.title2)
                    .fontWeight(.medium)
                    .foregroundStyle(.white.opacity(0.9))
                
                Text("戰鬥繼續進行...")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }
    
    private var countdownView: some View {
        HStack(spacing: 8) {
            Image(systemName: "timer")
            Text("\(countdown) 秒後自動從這")
        }
        .font(.subheadline)
        .foregroundStyle(.white.opacity(0.5))
    }
    
    // MARK: - Styles
    
    private var borderColor: Color {
        hasWinner ? .yellow : .purple
    }
    
    private var shadowColor: Color {
        hasWinner ? .yellow : .purple
    }
    
    private var headerGradient: LinearGradient {
        if hasWinner {
            return LinearGradient(
                colors: [.yellow, .orange],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                colors: [.purple, .blue],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
    
    // MARK: - Timer
    
    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in
                if countdown > 0 {
                    countdown -= 1
                } else {
                    timer?.invalidate()
                    timer = nil
                    onComplete()
                }
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct VictoryCheckPopup_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            // 背景模擬 GameView
            Color.blue.ignoresSafeArea()
            
            // 預覽無勝利者
            VictoryCheckPopup(
                hasWinner: false,
                winnerNames: [],
                countdown: .constant(5),
                onComplete: {}
            )
        }
        
        ZStack {
            Color.black.ignoresSafeArea()
            
            // 預覽有勝利者
            VictoryCheckPopup(
                hasWinner: true,
                winnerNames: ["Player A", "Player B"],
                countdown: .constant(5),
                onComplete: {}
            )
        }
    }
}
#endif
