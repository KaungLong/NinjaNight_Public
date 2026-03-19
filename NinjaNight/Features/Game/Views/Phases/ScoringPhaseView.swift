//
//  ScoringView.swift
//  NinjaNight
//
//  結算階段畫面
//  顯示單局勝負結果和榮譽標記獲得
//

import SwiftUI

// MARK: - ScoringView

/// 結算階段視圖
/// 顯示勝負結果、獲勝者、榮譽標記獲得情況
struct ScoringView: View {
    @ObservedObject var viewModel: GameViewModel
    
    private var roundResult: RoundResult? {
        viewModel.roundResult
    }
    
    private var currentPlayerId: String {
        viewModel.currentPlayer?.id ?? ""
    }
    
    private var publicPlayersTokenCounts: [String: Int] {
        var counts: [String: Int] = [:]
        for (playerId, publicData) in viewModel.publicPlayers {
            counts[playerId] = publicData.honorTokenCount
        }
        return counts
    }
    
    private var myHonorTokens: [HonorToken] {
        guard let currentPlayer = viewModel.currentPlayer,
              let myPublicData = viewModel.publicPlayers[currentPlayer.id] else {
            return []
        }
        return myPublicData.honorTokens
    }
    
    private var myHonorScore: Int {
        myHonorTokens.map { $0.value.rawValue }.reduce(0, +)
    }
    
    private var myRoundToken: HonorToken? {
        viewModel.drawnTokens[currentPlayerId]
    }
    
    private var winnerThemeColor: Color {
        switch roundResult?.winner {
        case .lotus: return Theme.lotusColor
        case .crane: return Theme.craneColor
        case .roninMastermind: return Theme.roninColor
        case .tie, .none: return Theme.warning
        }
    }
    
    private var hasConfirmed: Bool {
        viewModel.progress.completed.contains(currentPlayerId)
    }
    
    var body: some View {
        ZStack {
            NNBackground()
            
            VStack(spacing: Spacing.sm) {
                roundSummarySection
                
                myTokenStatusSection
                    .onTapGesture {
                        viewModel.showMyTokensSheet = true
                    }
                
                AllPlayersHonorStatusCard(
                    players: viewModel.allPlayersPublic,
                    tokenCounts: publicPlayersTokenCounts,
                    currentPlayerId: currentPlayerId,
                    drawnTokens: viewModel.drawnTokens
                )
                .frame(maxHeight: .infinity)
                
                footerSection
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            
            if viewModel.showVictoryCheckPopup {
                VictoryCheckPopup(
                    hasWinner: !(viewModel.finalWinners?.isEmpty ?? true),
                    winnerNames: viewModel.finalWinnerNames,
                    countdown: $viewModel.victoryCheckCountdown,
                    onComplete: {
                        viewModel.proceedAfterVictoryCheck()
                    }
                )
            }
        }
    }
    
    // MARK: - Round Summary
    
    private var roundSummarySection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let roundResult {
                HStack(spacing: Spacing.xs) {
                    Text(roundResult.winner.emoji)
                        .font(Typography.titleLarge)
                    Text(roundResult.winnerDisplayTextWithMastermind)
                        .font(Typography.titleSmall)
                        .foregroundStyle(Theme.textPrimary)
                        .fontWeight(.semibold)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                
                if let holderId = roundResult.mastermindHolder,
                   let holderName = viewModel.players.first(where: { $0.id == holderId })?.displayName {
                    Label("首腦：\(holderName)", systemImage: "brain.head.profile")
                        .font(Typography.bodySmall)
                        .foregroundStyle(Theme.mastermindColor)
                }
                
                Label("本回合獲得榮譽標記：\(roundResult.recipientCount) 人", systemImage: "rosette")
                    .font(Typography.bodySmall)
                    .foregroundStyle(Theme.honorTokenColor)
                
                if let myRoundToken {
                    Label("你本回合獲得榮譽標記（\(myRoundToken.value.rawValue) 分）", systemImage: "sparkles")
                        .font(Typography.captionLarge)
                        .foregroundStyle(Theme.success)
                }
            } else {
                HStack(spacing: Spacing.xs) {
                    ProgressView()
                        .tint(Theme.accent)
                    Text("結算資料同步中...")
                        .font(Typography.bodySmall)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .padding(Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(Theme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                        .stroke(winnerThemeColor.opacity(0.45), lineWidth: 1.1)
                )
        )
    }
    
    // MARK: - My Token Status
    
    private var myTokenStatusSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack {
                Text("\(GameEmoji.honorToken) 我的榮譽標記")
                    .font(Typography.labelLarge)
                    .foregroundStyle(Theme.textPrimary)
                
                Spacer()
                
                HStack(spacing: Spacing.xxs) {
                    Text("總計:")
                        .font(Typography.labelSmall)
                        .foregroundStyle(Theme.textSecondary)
                    Text("\(myHonorScore)分")
                        .font(Typography.labelLarge)
                        .foregroundStyle(Theme.warning)
                }
            }
            
            if myHonorTokens.isEmpty {
                Text("尚無榮譽標記")
                    .font(Typography.labelSmall)
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, Spacing.xs)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.xs) {
                        ForEach(myHonorTokens, id: \.id) { token in
                            HonorTokenRectCard(
                                token: token,
                                isNewThisRound: token.id == myRoundToken?.id,
                                sizeStyle: .compact
                            )
                        }
                    }
                }
            }
            
            Text("點擊可查看完整標記列表")
                .font(Typography.captionMedium)
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .fill(Theme.cardBackground)
        )
    }
    
    // MARK: - Footer
    
    private var footerSection: some View {
        VStack(spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                if !hasConfirmed {
                    Image(systemName: "hand.tap.fill")
                        .foregroundStyle(Theme.accent)
                    Text("請確認結算結果")
                        .foregroundStyle(Theme.textSecondary)
                } else if !viewModel.progress.isAllCompleted {
                    ProgressView()
                        .tint(Theme.accent)
                    Text("已確認，等待其他玩家（\(viewModel.progress.completed.count)/\(viewModel.progress.required.count)）")
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Theme.success)
                    Text("全體玩家已確認，等待進入下一階段")
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .font(Typography.bodySmall)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.xxs)
            
            NNButton(
                hasConfirmed ? "已確認" : "確認結果",
                style: hasConfirmed ? .ghost : .primary,
                icon: hasConfirmed ? "checkmark.circle.fill" : "checkmark.circle",
                isDisabled: hasConfirmed || roundResult == nil
            ) {
                viewModel.confirmScoringResult()
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct ScoringView_Previews: PreviewProvider {
    static var previews: some View {
        Text("ScoringView Preview")
    }
}
#endif
