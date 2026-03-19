//
//  SettingsViewModel.swift
//  NinjaNight
//
//  設定頁面 ViewModel — 管理暱稱修改、大頭貼、帳號刪除
//

import Foundation
import Combine

// MARK: - SettingsViewModel

@MainActor
final class SettingsViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var user: User?
    @Published var isSavingName = false
    @Published var isDeletingAccount = false
    @Published var deleteError: String?
    
    // MARK: - Dependencies
    
    private let authRepository: AuthRepository
    
    // MARK: - Initialization
    
    init(authRepository: AuthRepository) {
        self.authRepository = authRepository
        loadUser()
    }
    
    // MARK: - Load User
    
    private func loadUser() {
        Task {
            user = await authRepository.getCurrentUser()
        }
    }
    
    // MARK: - Update Display Name
    
    func updateDisplayName(_ newName: String) async {
        guard !newName.isEmpty, var updatedUser = user else { return }
        isSavingName = true
        defer { isSavingName = false }
        
        do {
            updatedUser.displayName = newName
            try await authRepository.updateUser(updatedUser)
            user = updatedUser
            Logger.info("Display name updated to: \(newName)")
        } catch {
            Logger.error(error, message: "Failed to update display name", category: .auth)
        }
    }
    
    // MARK: - Update Avatar
    
    func updateAvatar(emoji: String) async {
        guard var updatedUser = user else { return }
        
        do {
            updatedUser.avatarEmoji = emoji
            try await authRepository.updateUser(updatedUser)
            user = updatedUser
            Logger.info("Avatar updated to: \(emoji)")
        } catch {
            Logger.error(error, message: "Failed to update avatar", category: .auth)
        }
    }
    
    // MARK: - Delete Account
    
    func deleteAccount() async {
        isDeletingAccount = true
        deleteError = nil
        defer { isDeletingAccount = false }
        
        do {
            try await authRepository.deleteAccount()
            Logger.auth("Account deleted successfully")
        } catch {
            Logger.error(error, message: "Failed to delete account", category: .auth)
            deleteError = "刪除帳號失敗：\(error.localizedDescription)"
        }
    }
}
