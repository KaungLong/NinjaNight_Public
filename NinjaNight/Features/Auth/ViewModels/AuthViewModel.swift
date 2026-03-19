//
//  AuthViewModel.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import Combine

// MARK: - AuthViewModel

/// 認證 ViewModel
@MainActor
final class AuthViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var user: User?
    @Published var isLoading = false
    @Published var error: AuthError?
    @Published var showError = false
    
    // MARK: - Dependencies
    
    private let appleSignInUseCase: SignInWithAppleUseCase
    private let googleSignInUseCase: SignInWithGoogleUseCase
    private let googleSignInProvider: GoogleSignInProvider
    
    // MARK: - Initialization
    
    init(
        appleSignInUseCase: SignInWithAppleUseCase,
        googleSignInUseCase: SignInWithGoogleUseCase,
        googleSignInProvider: GoogleSignInProvider
    ) {
        self.appleSignInUseCase = appleSignInUseCase
        self.googleSignInUseCase = googleSignInUseCase
        self.googleSignInProvider = googleSignInProvider
        Logger.ui("AuthViewModel initialized")
    }
    
    // MARK: - Actions
    
    /// 使用 Apple 登入
    func signInWithApple(credential: AppleIDCredential) async {
        isLoading = true
        error = nil
        
        do {
            let user = try await appleSignInUseCase.execute(credential: credential)
            self.user = user
            
            Logger.auth("Sign in successful: \(user.displayName)")
        } catch let authError as AuthError {
            self.error = authError
            self.showError = true
            Logger.error(authError, message: "Sign in failed", category: .auth)
        } catch {
            self.error = .unknown(error)
            self.showError = true
            Logger.error(error, message: "Sign in failed", category: .auth)
        }
        
        isLoading = false
    }

    func signInWithGoogle() async {
        isLoading = true
        error = nil

        do {
            let credential = try await googleSignInProvider.signIn()
            let user = try await googleSignInUseCase.execute(credential: credential)
            self.user = user
            Logger.auth("Google sign in successful: \(user.displayName)")
        } catch let authError as AuthError {
            self.error = authError
            self.showError = true
            Logger.error(authError, message: "Google sign in failed", category: .auth)
        } catch {
            self.error = .unknown(error)
            self.showError = true
            Logger.error(error, message: "Google sign in failed", category: .auth)
        }

        isLoading = false
    }
    
    /// 清除錯誤
    func clearError() {
        error = nil
        showError = false
    }
}
