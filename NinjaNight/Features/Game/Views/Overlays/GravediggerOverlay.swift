//
//  GravediggerOverlay.swift
//  NinjaNight
//
//  掘墓人互動 Overlay - 全寬面板，替代按鈕區內聯顯示
//

import SwiftUI

struct GravediggerOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    let pendingData: [String: String]?
    let interactionType: InteractionType
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil
    
    @State private var detailCard: NinjaCard?

    private var overlayDescription: String {
        switch interactionType {
        case .gravediggerChoice:
            return "選擇一張棄牌"
        case .gravediggerAction:
            let cardTypeRaw = pendingData?["cardType"] ?? ""
            let cardNumber = pendingData?["cardNumber"] ?? ""
            let cardTypeName = NinjaCardType(rawValue: cardTypeRaw)?.displayName ?? cardTypeRaw
            return "選擇了 \(cardTypeName)#\(cardNumber)"
        default:
            return ""
        }
    }

    var body: some View {
        GameInteractionOverlay(
            icon: "⚰️",
            title: "掘墓人",
            step: interactionType == .gravediggerAction ? 2 : 1,
            totalSteps: 2,
            description: overlayDescription,
            isMinimized: isMinimized,
            onRequestMinimize: onRequestMinimize
        ) {
            switch interactionType {
            case .gravediggerChoice:
                cardChoiceContent
            case .gravediggerAction:
                selectedCardContent
            default:
                EmptyView()
            }
        } buttons: {
            switch interactionType {
            case .gravediggerChoice:
                EmptyView() // 選擇卡牌即提交
            case .gravediggerAction:
                actionButtons
            default:
                EmptyView()
            }
        }
        .sheet(item: $detailCard) { card in
            NinjaCardInfoSheet(card: card) {
                detailCard = nil
            }
        }
    }

    // MARK: - Card Choice Content

    private var cardChoiceContent: some View {
        let cards = GravediggerOverlay.parseCards(pendingData?["cards"])

        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: Spacing.sm) {
            ForEach(cards, id: \.id) { card in
                gravediggerCardTile(card: card)
            }
        }
    }
    
    @ViewBuilder
    private var selectedCardContent: some View {
        if let selectedCard {
            VStack(spacing: Spacing.xs) {
                gravediggerCardTile(card: selectedCard, submitsOnTap: false)
                
                Text("長按卡牌查看效果說明")
                    .font(Typography.captionSmall)
                    .foregroundStyle(Theme.textTertiary)
            }
        } else {
            EmptyView()
        }
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        let cardTypeRaw = pendingData?["cardType"] ?? ""
        let canUseImmediately = NinjaCardType(rawValue: cardTypeRaw)?.isActiveCard ?? false

        return HStack(spacing: Spacing.sm) {
            Button(action: { Task { await submitAction(action: "addToHand") } }) {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "hand.raised.fill")
                    Text("加入手牌")
                }
                .font(.subheadline.bold())
                .foregroundColor(Theme.backgroundPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.sm)
                .background(Theme.reflectorColor)
                .cornerRadius(Spacing.radiusMedium)
            }

            if canUseImmediately {
                Button(action: { Task { await submitAction(action: "useImmediately") } }) {
                    HStack(spacing: Spacing.xxs) {
                        Image(systemName: "bolt.fill")
                        Text("立即使用")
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
    
    private var selectedCard: NinjaCard? {
        guard interactionType == .gravediggerAction,
              let cardTypeRaw = pendingData?["cardType"],
              let cardType = NinjaCardType(rawValue: cardTypeRaw),
              let numberText = pendingData?["cardNumber"],
              let number = Int(numberText) else {
            return nil
        }
        
        let selectedId = pendingData?["selectedCardId"].flatMap(UUID.init(uuidString:)) ?? UUID()
        return NinjaCard(id: selectedId, type: cardType, number: number)
    }
    
    private func gravediggerCardTile(card: NinjaCard, submitsOnTap: Bool = true) -> some View {
        VStack(spacing: Spacing.xxs) {
            Image(systemName: card.type.iconName)
                .font(.title)
                .foregroundColor(card.type.themeColor)
            Text(card.type.displayName)
                .font(.caption.bold())
            Text("#\(card.number)")
                .font(.caption2)
            Text("長按查看")
                .font(Typography.captionSmall)
                .foregroundStyle(Theme.textTertiary)
        }
        .foregroundColor(Theme.textPrimary)
        .frame(width: 90, height: 112)
        .background(Theme.cardBackground)
        .cornerRadius(Spacing.radiusMedium)
        .overlay(
            RoundedRectangle(cornerRadius: Spacing.radiusMedium)
                .stroke(card.type.themeColor, lineWidth: 2)
        )
        .onTapGesture {
            guard submitsOnTap else { return }
            Task { await submitCardChoice(card: card) }
        }
        .onLongPressGesture(minimumDuration: 0.45) {
            let impact = UIImpactFeedbackGenerator(style: .light)
            impact.impactOccurred()
            detailCard = card
        }
    }

    // MARK: - Actions

    private func submitCardChoice(card: NinjaCard) async {
        await viewModel.submitGravediggerCardChoice(
            cardId: card.id.uuidString,
            cardType: card.type.rawValue,
            cardNumber: String(card.number)
        )
    }

    private func submitAction(action: String) async {
        await viewModel.submitGravediggerAction(action: action)
    }

    // MARK: - Helpers

    static func parseCards(_ cardsString: String?) -> [NinjaCard] {
        guard let cardsString = cardsString else { return [] }

        var cards: [NinjaCard] = []
        let cardStrings = cardsString.split(separator: ";").map { $0.trimmingCharacters(in: .init(charactersIn: ";")) }

        for cardStr in cardStrings {
            guard !cardStr.isEmpty else { continue }
            var id = ""
            var type = ""
            var number = 0

            let parts = cardStr.split(separator: "|")
            for part in parts {
                let keyValue = part.split(separator: ":")
                guard keyValue.count == 2 else { continue }
                let key = String(keyValue[0])
                let value = String(keyValue[1])

                switch key {
                case "id": id = value
                case "type": type = value
                case "number": number = Int(value) ?? 0
                default: break
                }
            }

            if let uuid = UUID(uuidString: id),
               let cardType = NinjaCardType(rawValue: type) {
                cards.append(NinjaCard(id: uuid, type: cardType, number: number))
            }
        }

        return cards
    }
}
