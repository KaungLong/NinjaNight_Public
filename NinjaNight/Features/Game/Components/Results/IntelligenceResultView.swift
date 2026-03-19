//
//  IntelligenceResultView.swift
//  NinjaNight
//
//  情報收集結果（密探/隱士）
//

import SwiftUI

struct IntelligenceResultView: View {
    let targetName: String
    let factionCard: FactionCard
    let ninjaCard: NinjaCard?
    let showCards: Bool
    let onDismiss: () -> Void
    
    @State private var detailCard: NinjaCard?

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ActionResultOverlay.resultHeader(
                icon: "eye.fill",
                title: "情報收集",
                subtitle: "\(targetName) 的身份"
            )

            HStack(spacing: Spacing.lg) {
                VStack(spacing: Spacing.xs) {
                    RevealedCardView(
                        factionCard: factionCard,
                        showFlipAnimation: showCards,
                        size: ninjaCard != nil ? .small : .medium
                    )
                    Text("流派牌")
                        .font(Typography.captionMedium)
                        .foregroundStyle(Theme.textSecondary)
                }

                if let ninjaCard = ninjaCard {
                    VStack(spacing: Spacing.xs) {
                        RevealedCardView(
                            ninjaCard: ninjaCard,
                            showFlipAnimation: showCards,
                            size: .small
                        )
                        .onLongPressGesture(minimumDuration: 0.45) {
                            let impact = UIImpactFeedbackGenerator(style: .light)
                            impact.impactOccurred()
                            detailCard = ninjaCard
                        }
                        Text("忍者牌")
                            .font(Typography.captionMedium)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            
            if ninjaCard != nil {
                Text("長按忍者牌查看效果說明")
                    .font(Typography.captionSmall)
                    .foregroundStyle(Theme.textTertiary)
            }

            ActionResultOverlay.makeDismissButton(onDismiss: onDismiss)
        }
        .sheet(item: $detailCard) { card in
            NinjaCardInfoSheet(card: card) {
                detailCard = nil
            }
        }
    }
}
