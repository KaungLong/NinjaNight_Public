//
//  HonorTokenReceivedView.swift
//  NinjaNight
//
//  榮譽標記獲取顯示組件
//  可複用於結算階段和殉道者反制
//

import SwiftUI

// MARK: - DisplayMode

/// 顯示模式
enum HonorTokenDisplayMode {
    /// 嵌入式（用於 ScoringView）
    case inline
    
    /// 全屏覆蓋（用於殉道者反制）
    case overlay
    
    /// 輕量提示
    case toast
}

// MARK: - HonorTokenReceivedView

/// 榮譽標記獲取顯示視圖
struct HonorTokenReceivedView: View {
    let events: [HonorTokenAwardEvent]
    let mode: HonorTokenDisplayMode
    var onDismiss: (() -> Void)?
    
    @State private var isAppearing = false
    
    var body: some View {
        switch mode {
        case .inline:
            inlineContent
        case .overlay:
            overlayContent
        case .toast:
            toastContent
        }
    }
    
    // MARK: - Inline Mode (ScoringView)
    
    private var inlineContent: some View {
        VStack(spacing: 16) {
            // 標題
            HStack(spacing: 8) {
                Text("🎁")
                    .font(.system(size: 20))
                Text("榮譽標記獲得者")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            }
            
            // 獲得者列表
            VStack(spacing: 10) {
                ForEach(events) { event in
                    HonorTokenEventRow(event: event)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }
    
    // MARK: - Overlay Mode (殉道者)
    
    private var overlayContent: some View {
        ZStack {
            // 背景遮罩
            Color.black.opacity(0.7)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss?()
                }
            
            // 內容
            VStack(spacing: 24) {
                // 標題
                VStack(spacing: 12) {
                    Text(events.first?.reason.emoji ?? "🎁")
                        .font(.system(size: 60))
                        .scaleEffect(isAppearing ? 1.0 : 0.5)
                        .opacity(isAppearing ? 1.0 : 0.0)
                    
                    Text("獲得榮譽標記")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(hex: "#FFD700"), Color(hex: "#FFA500")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }
                
                // 獲得者
                VStack(spacing: 16) {
                    ForEach(events) { event in
                        HonorTokenEventCard(event: event)
                    }
                }
                
                // 提示
                Text("點擊任意處繼續")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.6))
                    .padding(.top, 16)
            }
            .padding(32)
            .scaleEffect(isAppearing ? 1.0 : 0.8)
            .opacity(isAppearing ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                isAppearing = true
            }
        }
    }
    
    // MARK: - Toast Mode
    
    private var toastContent: some View {
        HStack(spacing: 12) {
            Text("🎁")
                .font(.system(size: 24))
            
            if let event = events.first {
                Text(event.displayDescription)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.8))
        )
    }
}

// MARK: - HonorTokenEventRow (Inline)

/// 榮譽標記獲得者行（用於列表）
struct HonorTokenEventRow: View {
    let event: HonorTokenAwardEvent
    
    var body: some View {
        HStack(spacing: 12) {
            // 玩家頭像
            Circle()
                .fill(Color.yellow.opacity(0.2))
                .frame(width: 40, height: 40)
                .overlay(
                    Text(String(event.playerName.prefix(1)))
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.yellow)
                )
            
            // 玩家名稱
            Text(event.playerName)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.white)
            
            Spacer()
            
            // 獲得原因和分數
            HStack(spacing: 8) {
                Text(event.reason.emoji)
                    .font(.system(size: 16))
                
                if let token = event.token {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .foregroundColor(.yellow)
                            .font(.system(size: 12))
                        Text("+\(token.value.rawValue)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.yellow)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.yellow.opacity(0.2))
                    )
                } else {
                    Text("+1")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.yellow)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.08))
        )
    }
}

// MARK: - HonorTokenEventCard (Overlay)

/// 榮譽標記獲得卡片（用於 Overlay）
struct HonorTokenEventCard: View {
    let event: HonorTokenAwardEvent
    
    var body: some View {
        VStack(spacing: 12) {
            // 玩家頭像
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#FFD700"), Color(hex: "#FFA500")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 70, height: 70)
                .overlay(
                    Text(String(event.playerName.prefix(1)))
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)
                )
                .shadow(color: .yellow.opacity(0.5), radius: 10)
            
            // 玩家名稱
            Text(event.playerName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
            
            // 獲得原因
            Text(event.reason.displayText)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.7))
            
            // 分數標籤
            if let token = event.token {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 18))
                    Text("+\(token.value.rawValue) 分")
                        .font(.system(size: 20, weight: .bold))
                }
                .foregroundColor(.yellow)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(Color.yellow.opacity(0.2))
                        .overlay(
                            Capsule()
                                .stroke(Color.yellow.opacity(0.5), lineWidth: 2)
                        )
                )
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.1))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.yellow.opacity(0.3), lineWidth: 2)
                )
        )
    }
}

// MARK: - Preview

#if DEBUG
struct HonorTokenReceivedView_Previews: PreviewProvider {
    static var events: [HonorTokenAwardEvent] {
        [
            HonorTokenAwardEvent(
                playerId: "1",
                playerName: "彥琮",
                reason: .roundWinner,
                token: HonorToken(value: .three)
            ),
            HonorTokenAwardEvent(
                playerId: "2",
                playerName: "春嬌",
                reason: .martyrCounter,
                token: HonorToken(value: .four)
            )
        ]
    }
    
    static var previews: some View {
        Group {
            // Inline
            HonorTokenReceivedView(events: events, mode: .inline)
                .padding()
                .background(Color(hex: "#1a1a2e"))
                .previewDisplayName("Inline Mode")
            
            // Overlay
            HonorTokenReceivedView(events: [events[0]], mode: .overlay)
                .previewDisplayName("Overlay Mode")
        }
    }
}
#endif
