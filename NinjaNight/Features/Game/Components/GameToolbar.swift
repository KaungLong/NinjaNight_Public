//
//  GameToolbar.swift
//  NinjaNight
//
//  固定底部工具列 - 遊戲日誌 + 玩家狀態
//  毛玻璃風格，所有遊戲階段共用
//

import SwiftUI

// MARK: - GameToolbar

/// 固定底部工具列
/// 位於畫面最底部，提供遊戲日誌和玩家狀態的快速入口
struct GameToolbar: View {
    @ObservedObject var logService: GameLogService
    let players: [Player]
    let currentPlayerId: String
    let viewerId: String
    let isGameEnded: Bool
    let round: Int
    let subPhase: ActionSubPhase?
    let step: ActionStep?

    @Binding var showGameLog: Bool
    @Binding var showPlayerInfo: Bool

    init(
        logService: GameLogService,
        players: [Player],
        currentPlayerId: String,
        viewerId: String,
        isGameEnded: Bool,
        round: Int,
        subPhase: ActionSubPhase? = nil,
        step: ActionStep? = nil,
        showGameLog: Binding<Bool>,
        showPlayerInfo: Binding<Bool>
    ) {
        self.logService = logService
        self.players = players
        self.currentPlayerId = currentPlayerId
        self.viewerId = viewerId
        self.isGameEnded = isGameEnded
        self.round = round
        self.subPhase = subPhase
        self.step = step
        self._showGameLog = showGameLog
        self._showPlayerInfo = showPlayerInfo
    }
    
    // 可見日誌數量
    private var visibleLogsCount: Int {
        logService.logs(forRound: round)
            .filter { !$0.displayMessage(viewerId: viewerId, isGameEnded: isGameEnded).isEmpty }
            .count
    }
    
    var body: some View {
        HStack {
            // 左側：玩家狀態按鈕
            toolbarButton(
                icon: "person.3.fill",
                label: "玩家",
                badgeCount: players.count,
                badgeColor: Theme.craneColor,
                isActive: showPlayerInfo
            ) {
                withAnimation(.spring(response: 0.3)) {
                    showPlayerInfo.toggle()
                    if showPlayerInfo { showGameLog = false }
                }
            }
            
            Spacer()

            // 中間：行動階段流程 pills，其他階段顯示回合數
            if let currentPhase = subPhase {
                VStack(spacing: 2) {
                    subPhasePillsRow(current: currentPhase)
                    phaseStatusLine(currentPhase: currentPhase)
                }
            } else {
                Text("R\(round)")
                    .font(Typography.labelLarge)
                    .foregroundStyle(Theme.textTertiary)
            }

            Spacer()
            
            // 右側：遊戲日誌按鈕
            toolbarButton(
                icon: "scroll.fill",
                label: "日誌",
                badgeCount: visibleLogsCount,
                badgeColor: .red,
                isActive: showGameLog
            ) {
                withAnimation(.spring(response: 0.3)) {
                    showGameLog.toggle()
                    if showGameLog { showPlayerInfo = false }
                }
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.bottom, Spacing.xs)
        .background(
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Theme.textTertiary.opacity(0.2))
                    .frame(height: 0.5)
                
                Rectangle()
                    .fill(.ultraThinMaterial)
            }
            .ignoresSafeArea(edges: .bottom)
        )
    }
    
    // MARK: - 子階段流程 Pills

    /// 整體為一個圓角長方體，各段緊貼無間距
    private func subPhasePillsRow(current: ActionSubPhase) -> some View {
        HStack(spacing: 0) {
            ForEach(ActionSubPhase.allCases, id: \.self) { phase in
                phaseSegment(phase: phase, isActive: phase == current)
            }
        }
        .background(Color.gray.opacity(0.14))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0))
        .overlay(
            UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 0)
                .stroke(Color.white.opacity(0.10), lineWidth: 0.7)
        )
    }

    private func phaseSegment(phase: ActionSubPhase, isActive: Bool) -> some View {
        let isPast = phase.rawValue < (subPhase?.rawValue ?? 0)
        return Text(phase.shortName)
            .font(.system(size: 16, weight: isActive ? .bold : .regular))
            .foregroundColor(
                isActive ? .white : (isPast ? Theme.textTertiary : Theme.textSecondary.opacity(0.6))
            )
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(
                isActive
                    ? phase.themeColor.opacity(0.70)
                    : Color.clear
            )
    }

    @ViewBuilder
    private func phaseStatusLine(currentPhase: ActionSubPhase) -> some View {
        if step == .execution {
            HStack(spacing: 3) {
                Circle()
                    .fill(Theme.honorTokenColor)
                    .frame(width: 5, height: 5)
                Text("執行中")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Theme.textPrimary)
            }
        } else if step == .cardSelection {
            Text(currentPhase.description)
                .font(.system(size: 16))
                .foregroundColor(Theme.textSecondary)
                .lineLimit(1)
        }
    }

    // MARK: - Toolbar Button
    
    private func toolbarButton(
        icon: String,
        label: String,
        badgeCount: Int,
        badgeColor: Color,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(isActive ? Theme.accent : Theme.textSecondary)
                    
                    // Badge
                    if badgeCount > 0 {
                        Text("\(min(badgeCount, 99))")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(badgeColor))
                            .offset(x: 10, y: -6)
                    }
                }
                .frame(width: 32, height: 24)
                
                Text(label)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textPrimary.opacity(0.82))
                    .shadow(color: Color.black.opacity(0.35), radius: 1, x: 0, y: 1)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#if DEBUG
#Preview("非行動階段（顯示回合數）") {
    VStack {
        Spacer()
        GameToolbar(
            logService: GameLogService(),
            players: (1...4).map { Player.mock(id: "\($0)", displayName: "P\($0)", isHost: $0 == 1) },
            currentPlayerId: "1",
            viewerId: "1",
            isGameEnded: false,
            round: 2,
            showGameLog: .constant(false),
            showPlayerInfo: .constant(false)
        )
    }
    .background(NNBackground())
}

#Preview("行動階段 — 選牌中（密探）") {
    VStack {
        Spacer()
        GameToolbar(
            logService: GameLogService(),
            players: (1...6).map { Player.mock(id: "\($0)", displayName: "P\($0)", isHost: $0 == 1) },
            currentPlayerId: "1",
            viewerId: "1",
            isGameEnded: false,
            round: 1,
            subPhase: .spy,
            step: .cardSelection,
            showGameLog: .constant(false),
            showPlayerInfo: .constant(false)
        )
    }
    .background(NNBackground())
}

#Preview("行動階段 — 執行中（騙徒）") {
    VStack {
        Spacer()
        GameToolbar(
            logService: GameLogService(),
            players: (1...6).map { Player.mock(id: "\($0)", displayName: "P\($0)", isHost: $0 == 1) },
            currentPlayerId: "1",
            viewerId: "1",
            isGameEnded: false,
            round: 1,
            subPhase: .trickster,
            step: .execution,
            showGameLog: .constant(false),
            showPlayerInfo: .constant(false)
        )
    }
    .background(NNBackground())
}

#Preview("行動階段 — 選牌中（上忍，最後階段）") {
    VStack {
        Spacer()
        GameToolbar(
            logService: GameLogService(),
            players: (1...8).map { Player.mock(id: "\($0)", displayName: "P\($0)", isHost: $0 == 1) },
            currentPlayerId: "1",
            viewerId: "1",
            isGameEnded: false,
            round: 3,
            subPhase: .jonin,
            step: .cardSelection,
            showGameLog: .constant(false),
            showPlayerInfo: .constant(false)
        )
    }
    .background(NNBackground())
}
#endif
