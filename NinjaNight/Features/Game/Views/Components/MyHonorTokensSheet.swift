//
//  MyHonorTokensSheet.swift
//  NinjaNight
//
//  我的榮譽標記詳情 Sheet
//  顯示自己持有的標記分數和距離勝利的進度
//

import SwiftUI

// MARK: - MyHonorTokensSheet

/// 我的榮譽標記詳情 Sheet
struct MyHonorTokensSheet: View {
    
    // MARK: - Properties
    
    let tokens: [HonorToken]
    @Environment(\.dismiss) private var dismiss
    
    // MARK: - Constants
    
    private let winningScore = GameConstants.winningScore  // 10 分
    
    // MARK: - Computed Properties
    
    private var totalScore: Int {
        tokens.map { $0.value.rawValue }.reduce(0, +)
    }
    
    private var progress: Double {
        Double(totalScore) / Double(winningScore)
    }
    
    private var pointsToWin: Int {
        max(0, winningScore - totalScore)
    }

    private var progressSpringResponse: Double {
        AppConfigStore.shared.scoringTokenProgressSpringResponse
    }
    
    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            ZStack {
                // 背景
                Color(hex: "#1A0F2E")
                    .ignoresSafeArea()
                
                VStack(spacing: 24) {
                    // 標題區
                    headerSection
                    
                    // 標記列表
                    tokenListSection
                    
                    // 進度區
                    progressSection
                    
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") {
                        dismiss()
                    }
                    .foregroundColor(.yellow)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            Text(GameEmoji.honorToken)
                .font(.system(size: 48))
            
            Text("我的榮譽標記")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.white)
            
            Text("共 \(tokens.count) 枚標記")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.6))
        }
    }
    
    // MARK: - Token List Section
    
    private var tokenListSection: some View {
        VStack(spacing: 12) {
            if tokens.isEmpty {
                emptyTokensView
            } else {
                tokenGridView
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }
    
    private var emptyTokensView: some View {
        VStack(spacing: 8) {
            Text("😔")
                .font(.system(size: 32))
            Text("還沒有榮譽標記")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.5))
            Text("贏得局數或使用殉道者可獲得標記")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.3))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
    
    private var tokenGridView: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 10
        ) {
            ForEach(tokens.sorted(by: { $0.value.rawValue > $1.value.rawValue })) { token in
                HonorTokenRectCard(token: token, sizeStyle: .regular)
                    .frame(maxWidth: .infinity)
            }
        }
    }
    
    // MARK: - Progress Section
    
    private var progressSection: some View {
        VStack(spacing: 16) {
            // 分數顯示
            HStack {
                Text("總分")
                    .font(.system(size: 16))
                    .foregroundColor(.white.opacity(0.7))
                
                Spacer()
                
                HStack(spacing: 4) {
                    Text("\(totalScore)")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.yellow)
                    Text("/ \(winningScore)")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            
            // 進度條
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // 背景
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(0.1))
                        .frame(height: 12)
                    
                    // 進度
                    RoundedRectangle(cornerRadius: 8)
                        .fill(
                            LinearGradient(
                                colors: [Color.yellow, Color.orange],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geometry.size.width * min(1.0, progress), height: 12)
                        .animation(.spring(response: progressSpringResponse), value: progress)
                }
            }
            .frame(height: 12)
            
            // 距離勝利提示
            if totalScore >= winningScore {
                victoryBanner
            } else {
                Text("距離勝利還差 \(pointsToWin) 分")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }
    
    private var victoryBanner: some View {
        HStack(spacing: 8) {
            Text("🎉")
                .font(.system(size: 20))
            Text("已達到勝利分數！")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.yellow)
            Text("🎉")
                .font(.system(size: 20))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.yellow.opacity(0.2))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.yellow.opacity(0.5), lineWidth: 1)
                )
        )
    }
}

// MARK: - TokenDetailCard

/// 單個標記詳情卡片
struct TokenDetailCard: View {
    
    let token: HonorToken
    
    var body: some View {
        VStack(spacing: 6) {
            // 標記視圖
            HonorTokenView(token: token, showValue: true, size: .medium)
            
            // 分數標籤
            Text("\(token.value.rawValue) 分")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.8))
        }
        .frame(width: 70, height: 80)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.05))
        )
    }
}

// MARK: - Preview

#Preview("With Tokens") {
    MyHonorTokensSheet(tokens: [
        HonorToken(value: .two),
        HonorToken(value: .three),
        HonorToken(value: .four),
        HonorToken(value: .three),
    ])
}

#Preview("Empty") {
    MyHonorTokensSheet(tokens: [])
}

#Preview("Near Victory") {
    MyHonorTokensSheet(tokens: [
        HonorToken(value: .four),
        HonorToken(value: .three),
        HonorToken(value: .two),
    ])
}

#Preview("Victory!") {
    MyHonorTokensSheet(tokens: [
        HonorToken(value: .four),
        HonorToken(value: .four),
        HonorToken(value: .three),
    ])
}
