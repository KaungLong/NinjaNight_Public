//
//  GameLogView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/30.
//

import SwiftUI

// MARK: - GameLogButton

/// 圓形 Log 按鈕（漂浮在畫面上）
struct GameLogButton: View {
    @ObservedObject var logService: GameLogService
    @Binding var isExpanded: Bool
    let round: Int
    let viewerId: String
    let isGameEnded: Bool
    
    // 計算當前輪次可見的日誌數量（與面板顯示一致）
    private var visibleLogsCount: Int {
        logService.logs(forRound: round)
            .filter { !$0.displayMessage(viewerId: viewerId, isGameEnded: isGameEnded).isEmpty }
            .count
    }
    
    var body: some View {
        Button {
            withAnimation(.spring(response: 0.3)) {
                isExpanded.toggle()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 50, height: 50)
                    .shadow(color: .black.opacity(0.2), radius: 4, x: 0, y: 2)
                
                Image(systemName: "scroll.fill")
                    .font(.title2)
                    .foregroundStyle(.primary)
                
                // 新日誌徽章（僅顯示可見的日誌數量）
                if visibleLogsCount > 0 {
                    Text("\(min(visibleLogsCount, 99))")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(4)
                        .background(Circle().fill(.red))
                        .offset(x: 18, y: -18)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - GameLogPanel

/// Log 面板（展開時顯示）
struct GameLogPanel: View {
    @ObservedObject var logService: GameLogService
    @Binding var isExpanded: Bool
    let viewerId: String
    let isGameEnded: Bool
    let round: Int
    
    // 過濾當前輪次的日誌
    private var filteredLogs: [GameLogEntry] {
        if isGameEnded {
            return logService.logs
        }
        return logService.logs(forRound: round)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // 標題區
            HStack {
                Image(systemName: "scroll.fill")
                    .foregroundColor(.orange)
                Text(isGameEnded ? "本局回顧" : "Round \(round) 記錄")
                    .font(.headline)
                
                Spacer()
                
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        isExpanded = false
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(.ultraThinMaterial)
            
            Divider()
            
            // 日誌列表
            if filteredLogs.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text(isGameEnded ? "本局尚無記錄" : "本輪暫無記錄")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(filteredLogs) { entry in
                                // 過濾空訊息（如其他玩家的 factionReceived）
                                let displayMsg = entry.displayMessage(viewerId: viewerId, isGameEnded: isGameEnded)
                                if !displayMsg.isEmpty {
                                    GameLogRow(
                                        entry: entry,
                                        viewerId: viewerId,
                                        isGameEnded: isGameEnded
                                    )
                                    .id(entry.id)
                                }
                            }
                        }
                        .padding()
                    }
                    .onChange(of: filteredLogs.count) { _, _ in
                        // 自動滾動到最新
                        if let lastId = filteredLogs.last?.id {
                            withAnimation {
                                proxy.scrollTo(lastId, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .frame(width: 320, height: 400)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
    }
}

// MARK: - GameLogRow

/// 單條日誌項目
struct GameLogRow: View {
    let entry: GameLogEntry
    let viewerId: String
    let isGameEnded: Bool
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(entry.type.icon)
                .font(.body)
            
            Text(entry.displayMessage(viewerId: viewerId, isGameEnded: isGameEnded))
                .font(.subheadline)
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
            
            Spacer()
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                // 減少 highlight 持續時間的視覺干擾，這裡改用簡單背景
                .fill(entry.isHighlight ? Color.yellow.opacity(0.2) : Color.clear)
        )
    }
}

// MARK: - GameLogAnnouncement

/// 即時公告 Toast（5 秒後自動消失）
struct GameLogAnnouncement: View {
    @ObservedObject var logService: GameLogService
    let viewerId: String
    let isGameEnded: Bool
    
    var body: some View {
        if logService.isShowingAnnouncement, let entry = logService.latestHighlight {
            VStack {
                HStack(spacing: 12) {
                    Text(entry.type.icon)
                        .font(.title2)
                    
                    Text(entry.displayMessage(viewerId: viewerId, isGameEnded: isGameEnded))
                        .font(.headline)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                    
                    Spacer()
                    
                    Button {
                        logService.dismissAnnouncement()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.bold())
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
                .padding(.horizontal)
                
                Spacer()
            }
            .transition(.move(edge: .top).combined(with: .opacity))
            .animation(.spring(response: 0.3), value: logService.isShowingAnnouncement)
        }
    }
}

// MARK: - Preview

#if DEBUG
struct GameLogView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            NNBackground()
            
            VStack {
                Spacer()
                GameLogPanel(
                    logService: {
                        let service = GameLogService()
                        for entry in GameLogEntry.mockLogs() {
                            service.append(entry)
                        }
                        return service
                    }(),
                    isExpanded: .constant(true),
                    viewerId: "p1",
                    isGameEnded: false,
                    round: 1
                )
                .padding()
            }
        }
    }
}
#endif
