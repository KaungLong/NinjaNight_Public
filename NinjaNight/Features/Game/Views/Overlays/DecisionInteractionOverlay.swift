//
//  DecisionInteractionOverlay.swift
//  NinjaNight
//
//  決策互動路由器 - 統一分發靈魂商販/掘墓人/百變者互動 Overlay
//

import SwiftUI

struct DecisionInteractionOverlay: View {
    @ObservedObject var viewModel: GameViewModel
    var isMinimized: Bool = false
    var onRequestMinimize: (() -> Void)? = nil

    var body: some View {
        if let pending = viewModel.pendingInteraction,
           pending.status == .waiting {
            let myId = viewModel.currentPlayer?.id

            switch pending.type {
            case .soulTraderChoice, .soulTraderViewFaction,
                 .soulTraderViewTokens, .soulTraderSelectMyToken:
                if pending.fromPlayerId == myId {
                    SoulTraderOverlay(
                        viewModel: viewModel,
                        pendingData: pending.data,
                        interactionType: pending.type,
                        isMinimized: isMinimized,
                        onRequestMinimize: onRequestMinimize
                    )
                }

            case .gravediggerChoice, .gravediggerAction:
                if pending.fromPlayerId == myId {
                    GravediggerOverlay(
                        viewModel: viewModel,
                        pendingData: pending.data,
                        interactionType: pending.type,
                        isMinimized: isMinimized,
                        onRequestMinimize: onRequestMinimize
                    )
                }

            case .shapeshifterConfirm:
                if pending.fromPlayerId == myId {
                    ShapeshifterOverlay(
                        viewModel: viewModel,
                        pendingData: pending.data,
                        isMinimized: isMinimized,
                        onRequestMinimize: onRequestMinimize
                    )
                }
            
            case .confirmReveal:
                if pending.fromPlayerId == myId {
                    TroublemakerRevealOverlay(
                        viewModel: viewModel,
                        pendingData: pending.data,
                        isMinimized: isMinimized,
                        onRequestMinimize: onRequestMinimize
                    )
                }

            default:
                EmptyView()
            }
        }
    }
}
