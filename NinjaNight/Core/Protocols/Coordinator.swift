//
//  Coordinator.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import UIKit

// MARK: - Coordinator Protocol

/// Coordinator 協議定義了導航流程的基本介面
/// 使用 MVVM-C 架構，Coordinator 負責管理畫面間的導航邏輯
protocol Coordinator: AnyObject {
    /// 子 Coordinator 陣列
    var childCoordinators: [Coordinator] { get set }
    
    /// 開始 Coordinator 流程
    func start()
}

// MARK: - Coordinator Extensions

extension Coordinator {
    /// 新增子 Coordinator
    func addChild(_ coordinator: Coordinator) {
        childCoordinators.append(coordinator)
    }
    
    /// 移除子 Coordinator
    func removeChild(_ coordinator: Coordinator) {
        childCoordinators.removeAll { $0 === coordinator }
    }
    
    /// 移除所有子 Coordinator
    func removeAllChildren() {
        childCoordinators.removeAll()
    }
}

// MARK: - NavigationCoordinator

/// 支援 NavigationStack 的 Coordinator
protocol NavigationCoordinator: Coordinator {
    associatedtype Route: Hashable
    
    /// 導航路徑
    var navigationPath: NavigationPath { get set }
    
    /// 導航到指定路由
    func navigate(to route: Route)
    
    /// 返回上一頁
    func pop()
    
    /// 返回根頁面
    func popToRoot()
}

extension NavigationCoordinator {
    func pop() {
        guard !navigationPath.isEmpty else { return }
        navigationPath.removeLast()
    }
    
    func popToRoot() {
        navigationPath = NavigationPath()
    }
}
