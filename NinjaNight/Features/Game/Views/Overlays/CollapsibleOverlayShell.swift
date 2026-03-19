//
//  CollapsibleOverlayShell.swift
//  NinjaNight
//
//  可收折 Overlay 共用殼
//

import SwiftUI

struct CollapsibleOverlayShell<Panel: View>: View {
    let backgroundOpacity: Double
    let isMinimized: Bool
    let isMinimizable: Bool
    let minimizedPanelOffset: CGFloat
    let minimizedPanelOpacity: Double
    let onRequestMinimize: (() -> Void)?
    @ViewBuilder let panel: () -> Panel

    init(
        backgroundOpacity: Double = 0.7,
        isMinimized: Bool,
        isMinimizable: Bool = true,
        minimizedPanelOffset: CGFloat = 480,
        minimizedPanelOpacity: Double = 0.02,
        onRequestMinimize: (() -> Void)? = nil,
        @ViewBuilder panel: @escaping () -> Panel
    ) {
        self.backgroundOpacity = backgroundOpacity
        self.isMinimized = isMinimized
        self.isMinimizable = isMinimizable
        self.minimizedPanelOffset = minimizedPanelOffset
        self.minimizedPanelOpacity = minimizedPanelOpacity
        self.onRequestMinimize = onRequestMinimize
        self.panel = panel
    }

    var body: some View {
        ZStack {
            NNOverlayBackground(opacity: backgroundOpacity)
                .ignoresSafeArea()
                .opacity(isMinimized ? 0 : 1)
                .allowsHitTesting(!isMinimized)
                .onTapGesture {
                    guard isMinimizable else { return }
                    onRequestMinimize?()
                }

            panel()
                .offset(y: isMinimized ? minimizedPanelOffset : 0)
                .opacity(isMinimized ? minimizedPanelOpacity : 1)
                .allowsHitTesting(!isMinimized)
        }
        .animation(Theme.springAnimation, value: isMinimized)
    }
}
