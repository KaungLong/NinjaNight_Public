//
//  LobbyViewModel.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Combine

// MARK: - LobbyViewModel

/// 大廳 ViewModel
@MainActor
final class LobbyViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var user: User?
    @Published var isLoading = false
    
    // MARK: - Initialization
    
    init() {
        Logger.ui("LobbyViewModel initialized")
    }
    
    // MARK: - Actions
    
    func loadUserData() async {
        // TODO: 載入用戶資料
    }
}
