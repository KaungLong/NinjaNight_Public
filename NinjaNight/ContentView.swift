//
//  ContentView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI

// MARK: - ContentView

/// App 主畫面容器
/// 根據 AppCoordinator 的狀態切換顯示不同畫面
struct ContentView: View {
    
    // MARK: - Properties
    
    @StateObject private var appCoordinator: AppCoordinator

    init(appCoordinator: AppCoordinator) {
        self._appCoordinator = StateObject(wrappedValue: appCoordinator)
    }
    
    // MARK: - Body
    
    var body: some View {
        AppCoordinatorView(coordinator: appCoordinator)
    }
}

// MARK: - Preview

#Preview {
    ContentView(appCoordinator: .preview)
}
