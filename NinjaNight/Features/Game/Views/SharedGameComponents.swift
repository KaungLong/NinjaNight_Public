//
//  SharedGameComponents.swift
//  NinjaNight
//
//  從 GameView.swift 抽出的共用 UI 元件
//

import SwiftUI

// MARK: - Progress Indicator

struct ProgressIndicator: View {
    let progress: GameProgress
    
    var body: some View {
        HStack(spacing: 4) {
            Text("\(progress.completed.count)/\(progress.required.count)")
                .font(.caption)
                .foregroundColor(.white.opacity(0.7))
            
            ProgressView(value: progress.completionPercentage)
                .progressViewStyle(LinearProgressViewStyle(tint: .green))
                .frame(width: 60)
        }
    }
}

// MARK: - Selectable Card View

struct SelectableCardView: View {
    let card: NinjaCard
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isSelected ? Color.yellow : Color.gray.opacity(0.4))
                        .frame(width: 100, height: 140)
                        .shadow(color: isSelected ? .yellow.opacity(0.5) : .clear, radius: 8)
                    
                    VStack(spacing: 8) {
                        Image(systemName: card.type.iconName)
                            .font(.title)
                            .foregroundColor(isSelected ? .black : .white)
                        
                        Text(card.type.displayName)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(isSelected ? .black : .white)
                        
                        Text("#\(card.number)")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(isSelected ? .black : .white)
                    }
                }
            }
        }
        .scaleEffect(isSelected ? 1.1 : 1.0)
        .animation(.spring(response: 0.3), value: isSelected)
    }
}

// MARK: - Player Avatar Grid

struct PlayerAvatarGrid: View {
    let players: [Player]
    let selectedId: String?
    let onSelect: (String) -> Void
    
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 16) {
            ForEach(players, id: \.id) { player in
                PlayerAvatar(
                    player: player,
                    isSelected: selectedId == player.id,
                    onTap: { onSelect(player.id) }
                )
            }
        }
        .padding(.horizontal)
    }
}

struct PlayerAvatar: View {
    let player: Player
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .fill(isSelected ? Color.yellow : Color.gray.opacity(0.3))
                        .frame(width: 60, height: 60)
                    
                    Text(String(player.displayName.prefix(1)))
                        .font(.title2)
                        .foregroundColor(.white)
                }
                
                Text(player.displayName)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Target Player Button

struct TargetPlayerButton: View {
    let player: Player
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(isSelected ? Color.yellow : Color.gray.opacity(0.3))
                        .frame(width: 70, height: 70)
                        .shadow(color: isSelected ? .yellow.opacity(0.5) : .clear, radius: 8)
                    
                    VStack(spacing: 2) {
                        Image(systemName: "person.fill")
                            .font(.title2)
                            .foregroundColor(isSelected ? .black : .white)
                        
                        Text(String(player.displayName.prefix(1)))
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(isSelected ? .black : .white)
                    }
                }
                
                Text(player.displayName)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .scaleEffect(isSelected ? 1.1 : 1.0)
        .animation(.spring(response: 0.3), value: isSelected)
    }
}

// MARK: - Revealed Info Card

struct RevealedInfoCard: View {
    let info: RevealedInfo
    
    var body: some View {
        VStack(spacing: 12) {
            Text("\(info.targetName) 的資訊")
                .font(.headline)
                .foregroundColor(.white)
            
            // 顯示派系資訊
            if let faction = info.faction {
                HStack {
                    Text("派系:")
                        .foregroundColor(.white.opacity(0.7))
                    Text(faction.displayName)
                        .foregroundColor(.yellow)
                        .fontWeight(.semibold)
                }
            }
            
            // 顯示忍者牌資訊（隱士效果）
            if let cards = info.cards, !cards.isEmpty {
                VStack(spacing: 4) {
                    Text("忍者牌:")
                        .foregroundColor(.white.opacity(0.7))
                    
                    ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                        Text("\(card.type) #\(card.number)")
                            .foregroundColor(.cyan)
                            .fontWeight(.semibold)
                    }
                }
            }
            
            // 顯示榮譽標記資訊（靈魂商販效果）
            if let tokens = info.honorTokens, !tokens.isEmpty {
                VStack(spacing: 4) {
                    Text("榮譽標記:")
                        .foregroundColor(.white.opacity(0.7))
                    
                    HStack(spacing: 8) {
                        ForEach(Array(tokens.enumerated()), id: \.offset) { _, value in
                            HStack(spacing: 4) {
                                Image(systemName: "trophy.fill")
                                    .foregroundColor(.yellow)
                                Text("\(value)分")
                                    .foregroundColor(.yellow)
                                    .fontWeight(.semibold)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.yellow.opacity(0.2))
                            .cornerRadius(8)
                        }
                    }
                }
            } else if info.honorTokens != nil {
                // 有查看但沒有標記
                Text("無榮譽標記")
                    .foregroundColor(.white.opacity(0.6))
                    .font(.caption)
            }
        }
        .padding()
        .background(Color.black.opacity(0.6))
        .cornerRadius(12)
    }
}

// MARK: - Hand Cards View (Legacy - kept for compatibility)
// NOTE: FixedHandCardsView, FixedSlotCardView, HandCardEmptySlotView 
// have been moved to ActionPhase/HandCardsSection.swift

struct HandCardsView: View {
    let cards: [NinjaCard]
    let selectedIndex: Int?
    let onSelect: (Int) -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                CardView(
                    card: card,
                    isSelected: selectedIndex == index,
                    onTap: { onSelect(index) }
                )
            }
        }
        .padding(.horizontal)
    }
}

// MARK: - Card View

struct CardView: View {
    let card: NinjaCard
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isSelected ? Color.yellow : Color.gray.opacity(0.3))
                        .frame(width: 80, height: 120)
                    
                    VStack {
                        Text(card.displayText)
                            .font(.caption)
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                        
                        Text("#\(card.number)")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.yellow : Color.clear, lineWidth: 3)
        )
    }
}

// MARK: - Action Buttons

struct ActionButtons: View {
    let onConfirm: () -> Void
    let onSkip: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            Button(action: onSkip) {
                Text("放棄")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.gray.opacity(0.5))
                    .cornerRadius(12)
            }
            
            Button(action: onConfirm) {
                Text("確認")
                    .font(.headline)
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.yellow)
                    .cornerRadius(12)
            }
        }
        .padding(.horizontal, 32)
    }
}

// MARK: - Coming Soon View

struct ComingSoonView: View {
    let onExit: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "hammer.fill")
                .font(.system(size: 80))
                .foregroundColor(.yellow)
            
            Text("後續功能開發中")
                .font(.title)
                .foregroundColor(.white)
            
            Text("密探階段已完成\n其他階段即將推出！")
                .font(.body)
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
            
            Spacer()
            
            Button(action: onExit) {
                Text("返回大廳")
                    .font(.headline)
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.yellow)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 32)
        }
    }
}
