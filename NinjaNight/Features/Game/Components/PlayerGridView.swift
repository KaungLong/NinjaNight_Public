//
//  PlayerGridView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/25.
//

import SwiftUI

// MARK: - PlayerGridView

/// 玩家網格佈局
/// 將玩家以長方形網格排列，當前玩家高亮顯示
struct PlayerGridView: View {

    // MARK: - Properties

    let players: [Player]
    let currentPlayerId: String?
    let selectablePlayerIds: Set<String>
    let selectedPlayerId: String?
    let showFaction: Bool
    let onPlayerSelected: ((Player) -> Void)?

    // MARK: - Computed Constants

    /// 根據玩家數量決定每行顯示幾個
    private var columns: Int {
        switch players.count {
        case 1...3: return players.count
        case 4: return 2
        case 5...6: return 3
        case 7...9: return 3
        default: return 4
        }
    }

    /// 網格列定義
    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: columns)
    }

    /// 根據玩家數量動態調整頭像大小
    private var avatarSize: CGFloat {
        switch players.count {
        case 1...4: return 60
        case 5...6: return 55
        case 7...9: return 50
        default: return 45
        }
    }

    // MARK: - Initialization

    init(
        players: [Player],
        currentPlayerId: String? = nil,
        selectablePlayerIds: Set<String> = [],
        selectedPlayerId: String? = nil,
        showFaction: Bool = false,
        onPlayerSelected: ((Player) -> Void)? = nil
    ) {
        self.players = players
        self.currentPlayerId = currentPlayerId
        self.selectablePlayerIds = selectablePlayerIds
        self.selectedPlayerId = selectedPlayerId
        self.showFaction = showFaction
        self.onPlayerSelected = onPlayerSelected
    }

    // MARK: - Body

    var body: some View {
        LazyVGrid(columns: gridColumns, spacing: Spacing.md) {
            ForEach(players) { player in
                playerCell(player: player)
            }
        }
        .padding(Spacing.md)
    }
}

// MARK: - Subviews

extension PlayerGridView {
    private func playerCell(player: Player) -> some View {
        let isSelectable = selectablePlayerIds.contains(player.id)
        let isSelected = selectedPlayerId == player.id
        let isMe = player.id == currentPlayerId

        return VStack(spacing: Spacing.xs) {
            // 頭像
            PlayerAvatarView(
                player: player,
                isSelectable: isSelectable,
                isSelected: isSelected,
                showFaction: showFaction,
                avatarSize: avatarSize
            ) {
                if isSelectable {
                    onPlayerSelected?(player)
                }
            }

            // 玩家名稱
            HStack(spacing: 4) {
                Text(player.displayName)
                    .font(Typography.captionSmall)
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)

                if isMe {
                    Text("(你)")
                        .font(Typography.captionSmall)
                        .foregroundStyle(Theme.accent)
                }
            }

            // 狀態指示
            if !player.isAlive {
                Text(GameEmoji.skull)
                    .font(.system(size: 12))
            } else if player.status == .acted {
                Text("✓")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.green)
            }
        }
        .padding(Spacing.sm)
        .background(cellBackground(isMe: isMe, isSelected: isSelected))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func cellBackground(isMe: Bool, isSelected: Bool) -> some View {
        Group {
            if isSelected {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Theme.accent.opacity(0.3))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.accent, lineWidth: 2)
                    )
            } else if isMe {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.3), lineWidth: 1)
                    )
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.05))
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct PlayerGridView_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            VStack(spacing: 24) {
                previewSection(title: "4 Players", count: 4)
                previewSection(title: "6 Players", count: 6)
                previewSection(title: "8 Players", count: 8)
                previewSection(title: "11 Players (Max)", count: 11)
            }
            .padding()
        }
        .background(Color(hex: "#1A0F2E"))
    }

    static func previewSection(title: String, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)

            PlayerGridView(
                players: makePlayers(count: count),
                currentPlayerId: "player_\(count - 1)",
                selectablePlayerIds: Set((0..<count-1).map { "player_\($0)" }),
                selectedPlayerId: count > 2 ? "player_1" : nil
            )
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.3))
            )
        }
    }

    static func makePlayers(count: Int) -> [Player] {
        let names = ["小明", "小華", "阿強", "小美", "阿龍", "小芳", "阿傑", "小雯", "阿德", "小玲", "阿豪"]

        return (0..<count).map { i in
            var player = Player.mock(
                id: "player_\(i)",
                displayName: names[i % names.count],
                isHost: i == 0
            )
            if i == 2 {
                player.isAlive = false
                player.status = .dead
            }
            if i == 1 {
                player.status = .acted
            }
            return player
        }
    }
}
#endif
