//
//  TroublemakerRevealOverlay.swift
//  NinjaNight
//
//  搗蛋鬼揭示決策 Overlay - 取代按鈕區內聯顯示
//

import SwiftUI

struct TroublemakerRevealOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    let pendingData: [String: String]?
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil

    private var targetId: String? {
        pendingData?["targetId"]
    }

    private var targetName: String {
        pendingData?["targetName"] ?? "目標"
    }

    private var factionDisplayText: String {
        pendingData?["factionDisplayText"] ?? "未知流派"
    }

    var body: some View {
        GameInteractionOverlay(
            icon: "😈",
            title: "搗蛋鬼（騙徒 #3）",
            step: nil,
            totalSteps: nil,
            description: "你查看了 \(targetName) 的流派牌，是否公開？",
            isMinimized: isMinimized,
            onRequestMinimize: onRequestMinimize
        ) {
            VStack(spacing: Spacing.sm) {
                Text(factionDisplayText)
                    .font(.title3.bold())
                    .foregroundColor(Theme.honorTokenColor)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, Spacing.xs)
        } buttons: {
            HStack(spacing: Spacing.sm) {
                Button(action: { Task { await submitRevealChoice(shouldReveal: false) } }) {
                    HStack(spacing: Spacing.xxs) {
                        Image(systemName: "eye.slash.fill")
                        Text("保密")
                    }
                    .font(.subheadline.bold())
                    .foregroundColor(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.sm)
                    .background(Color.gray.opacity(0.7))
                    .cornerRadius(Spacing.radiusMedium)
                }

                Button(action: { Task { await submitRevealChoice(shouldReveal: true) } }) {
                    HStack(spacing: Spacing.xxs) {
                        Image(systemName: "megaphone.fill")
                        Text("公開揭示")
                    }
                    .font(.subheadline.bold())
                    .foregroundColor(Theme.backgroundPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.sm)
                    .background(Theme.tricksterColor)
                    .cornerRadius(Spacing.radiusMedium)
                }
            }
        }
    }

    private func submitRevealChoice(shouldReveal: Bool) async {
        guard let targetId else { return }
        await viewModel.submitTroublemakerRevealChoice(targetId: targetId, shouldReveal: shouldReveal)
    }
}
