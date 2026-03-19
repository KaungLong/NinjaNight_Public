//
//  SoulTraderOverlay.swift
//  NinjaNight
//
//  靈魂商販互動 Overlay - 全寬面板，替代按鈕區內聯顯示
//

import SwiftUI

struct SoulTraderOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    let pendingData: [String: String]?
    let interactionType: InteractionType
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil

    private var overlayDescription: String {
        switch interactionType {
        case .soulTraderChoice:
            let targetName = pendingData?["targetName"] ?? "目標"
            let targetHasTokens = pendingData?["targetHasTokens"] != "false"
            return targetHasTokens ? "你要查看 \(targetName) 的什麼？" : "\(targetName) 沒有榮譽標記，只能查看流派"
        case .soulTraderViewFaction:
            let targetName = pendingData?["targetName"] ?? "目標"
            return "\(targetName) 的流派已揭示"
        case .soulTraderViewTokens:
            let targetName = pendingData?["targetName"] ?? "目標"
            return "\(targetName) 的榮譽標記"
        case .soulTraderSelectMyToken:
            let theirTokenValue = pendingData?["selectedTheirTokenValue"] ?? "?"
            return "選擇你的標記交換 \(theirTokenValue) 分"
        default:
            return ""
        }
    }

    private var progress: (step: Int, total: Int) {
        switch interactionType {
        case .soulTraderChoice:
            return (1, 4)
        case .soulTraderViewFaction, .soulTraderViewTokens:
            return (2, 4)
        case .soulTraderSelectMyToken:
            return (3, 4)
        default:
            return (1, 4)
        }
    }

    var body: some View {
        GameInteractionOverlay(
            icon: "👻",
            title: "靈魂商販",
            step: progress.step,
            totalSteps: progress.total,
            description: overlayDescription,
            isMinimized: isMinimized,
            onRequestMinimize: onRequestMinimize
        ) {
            // Content slot
            switch interactionType {
            case .soulTraderChoice:
                EmptyView()
            case .soulTraderViewFaction:
                factionContent
            case .soulTraderViewTokens:
                tokensContent
            case .soulTraderSelectMyToken:
                myTokensContent
            default:
                EmptyView()
            }
        } buttons: {
            // Buttons slot
            switch interactionType {
            case .soulTraderChoice:
                choiceButtons
            case .soulTraderViewFaction:
                factionButtons
            case .soulTraderViewTokens:
                tokensButtons
            case .soulTraderSelectMyToken:
                EmptyView() // 選擇標記即提交
            default:
                EmptyView()
            }
        }
    }

    // MARK: - Choice Buttons

    private var choiceButtons: some View {
        let targetHasTokens = pendingData?["targetHasTokens"] != "false"

        return HStack(spacing: Spacing.sm) {
            Button(action: { Task { await submitChoice(viewFaction: true) } }) {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "person.fill.questionmark")
                    Text("查看流派")
                }
                .font(.subheadline.bold())
                .foregroundColor(Theme.backgroundPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.sm)
                .background(Theme.reflectorColor)
                .cornerRadius(Spacing.radiusMedium)
            }

            Button(action: { Task { await submitChoice(viewFaction: false) } }) {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "dollarsign.circle.fill")
                    Text("查看標記")
                }
                .font(.subheadline.bold())
                .foregroundColor(Theme.backgroundPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.sm)
                .background(Theme.honorTokenColor)
                .cornerRadius(Spacing.radiusMedium)
            }
            .disabled(!targetHasTokens)
            .opacity(targetHasTokens ? 1.0 : 0.4)
        }
    }

    // MARK: - Faction Content & Buttons

    private var factionContent: some View {
        let factionDisplayText = pendingData?["factionDisplayText"] ?? "未知流派"
        let canExchange = pendingData?["canExchange"] == "true"

        return VStack(spacing: Spacing.sm) {
            Text(factionDisplayText)
                .font(.title2.bold())
                .foregroundColor(Theme.honorTokenColor)

            if canExchange && !viewModel.myTokens.isEmpty {
                Text("選擇你的標記進行交換：")
                    .font(Typography.bodyMedium)
                    .foregroundColor(Theme.textSecondary)

                myTokensSelectionGrid(isRouteA: true)
            }
        }
    }

    @ViewBuilder
    private var factionButtons: some View {
        let canExchange = pendingData?["canExchange"] == "true"
        if !(canExchange && !viewModel.myTokens.isEmpty) {
            confirmButton
        }
    }

    // MARK: - Tokens Content & Buttons

    private var tokensContent: some View {
        Group {
            if viewModel.targetHonorTokens.isEmpty {
                Text("無標記")
                    .font(Typography.bodyMedium)
                    .foregroundColor(Theme.textTertiary)
            } else {
                theirTokensSelectionGrid
            }
        }
    }

    @ViewBuilder
    private var tokensButtons: some View {
        if viewModel.myTokens.isEmpty {
            confirmButton
        }
    }

    // MARK: - My Tokens Content

    private var myTokensContent: some View {
        myTokensSelectionGrid(isRouteA: false)
    }

    // MARK: - Shared Components

    private var confirmButton: some View {
        Button(action: { Task { await viewModel.submitSoulTraderConfirm() } }) {
            HStack(spacing: Spacing.xxs) {
                Image(systemName: "checkmark.circle.fill")
                Text("確認")
            }
            .font(.subheadline.bold())
            .foregroundColor(Theme.backgroundPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.sm)
            .background(Theme.honorTokenColor)
            .cornerRadius(Spacing.radiusMedium)
        }
    }

    @ViewBuilder
    private func myTokensSelectionGrid(isRouteA: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: Spacing.sm) {
            ForEach(viewModel.myTokens, id: \.id) { token in
                Button(action: { Task { await submitMyTokenSelection(token: token, isRouteA: isRouteA) } }) {
                    VStack(spacing: Spacing.xxs / 2) {
                        Image(systemName: "star.circle.fill")
                            .font(.title2)
                            .foregroundColor(Theme.honorTokenColor)
                        Text("\(token.value.rawValue)分")
                            .font(.caption.bold())
                            .foregroundColor(Theme.textPrimary)
                    }
                    .frame(width: 70, height: 70)
                    .background(Theme.cardBackground)
                    .cornerRadius(Spacing.radiusSmall)
                }
            }
        }
    }

    private var theirTokensSelectionGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: Spacing.sm) {
            ForEach(viewModel.targetHonorTokens, id: \.id) { token in
                Button(action: { Task { await submitTheirTokenSelection(token: token) } }) {
                    VStack(spacing: Spacing.xxs / 2) {
                        Image(systemName: "star.circle.fill")
                            .font(.title2)
                            .foregroundColor(Theme.tricksterColor)
                        Text("\(token.value.rawValue)分")
                            .font(.caption.bold())
                            .foregroundColor(Theme.textPrimary)
                    }
                    .frame(width: 70, height: 70)
                    .background(Theme.cardBackground)
                    .cornerRadius(Spacing.radiusSmall)
                }
            }
        }
    }

    // MARK: - Actions

    private func submitChoice(viewFaction: Bool) async {
        guard let targetId = pendingData?["targetId"] else { return }
        await viewModel.submitSoulTraderChoice(targetId: targetId, viewFaction: viewFaction)
    }

    private func submitMyTokenSelection(token: HonorToken, isRouteA: Bool) async {
        guard let targetId = pendingData?["targetId"] else { return }
        let theirTokenId = pendingData?["selectedTheirTokenId"]
        await viewModel.submitSoulTraderMyTokenSelection(
            myTokenId: token.id.uuidString,
            theirTokenId: theirTokenId,
            targetId: targetId,
            isRouteA: isRouteA
        )
    }

    private func submitTheirTokenSelection(token: HonorToken) async {
        guard let targetId = pendingData?["targetId"] else { return }
        await viewModel.submitSoulTraderTheirTokenSelection(
            theirTokenId: token.id.uuidString,
            theirTokenValue: String(token.value.rawValue),
            targetId: targetId
        )
    }
}
