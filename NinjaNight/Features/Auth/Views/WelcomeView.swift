//
//  WelcomeView.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import SwiftUI
import AuthenticationServices

// MARK: - WelcomeView

struct WelcomeView: View {
    
    // MARK: - Constants
    
    private enum Constants {
        static let logoSize: CGFloat = 160
        static let logoCornerRadius: CGFloat = 36
    }
    
    // MARK: - Properties
    
    @StateObject private var viewModel: AuthViewModel
    @State private var showingError = false
    @State private var isAppeared = false
    
    // MARK: - Callbacks
    
    var onSignInSuccess: ((User) -> Void)?
    
    // MARK: - Initialization
    
    init(viewModel: AuthViewModel, onSignInSuccess: ((User) -> Void)? = nil) {
        self._viewModel = StateObject(wrappedValue: viewModel)
        self.onSignInSuccess = onSignInSuccess
    }
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            backgroundView
            
            VStack(spacing: 0) {
                Spacer()
                
                logoSection
                
                Spacer()
                
                signInSection
                    .padding(.bottom, Spacing.xxl)
            }
            .padding(.horizontal, Spacing.screenPadding)
            
            if viewModel.isLoading {
                loadingOverlay
            }
        }
        .alert("登入失敗", isPresented: $showingError) {
            Button("確定", role: .cancel) {
                viewModel.clearError()
            }
            .accessibilityLabel("關閉錯誤提示")
        } message: {
            Text(viewModel.error?.localizedDescription ?? "發生未知錯誤")
        }
        .onChange(of: viewModel.showError) { _, newValue in
            showingError = newValue
        }
        .onChange(of: viewModel.user) { _, user in
            if let user = user {
                onSignInSuccess?(user)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5).delay(0.2)) {
                isAppeared = true
            }
        }
    }
    
    // MARK: - Background
    
    private var backgroundView: some View {
        NNBackground()
    }
    
    // MARK: - Logo Section
    
    private var logoSection: some View {
        VStack(spacing: Spacing.lg) {
            // App Icon
            Image("NinjaNightLogo")
                .resizable()
                .scaledToFit()
                .frame(width: Constants.logoSize, height: Constants.logoSize)
                .clipShape(RoundedRectangle(cornerRadius: Constants.logoCornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: Constants.logoCornerRadius)
                        .stroke(Theme.craneColor.opacity(0.3), lineWidth: 2)
                )
                .scaleEffect(isAppeared ? 1 : 0.8)
                .opacity(isAppeared ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.7), value: isAppeared)
            
            // Title
            VStack(spacing: Spacing.xs) {
                Text("NinjaNight")
                    .font(Typography.displayMedium)
                    .foregroundStyle(Theme.textPrimary)
                
                Text("忍者之夜")
                    .font(Typography.titleMedium)
                    .foregroundStyle(Theme.textSecondary)
            }
            
            // Faction Tags
            HStack(spacing: Spacing.sm) {
                FactionTag(faction: .lotus)
                FactionTag(faction: .crane)
                FactionTag(faction: .ronin)
            }
            .padding(.top, Spacing.sm)
        }
    }
    
    // MARK: - Sign In Section
    
    private var signInSection: some View {
        VStack(spacing: Spacing.md) {
            SignInWithAppleButton(.signIn) { request in
                let hashedNonce = NonceManager.shared.generateNonce()
                request.requestedScopes = [.fullName, .email]
                request.nonce = hashedNonce
            } onCompletion: { result in
                handleSignInResult(result)
            }
            .signInWithAppleButtonStyle(.white)
            .frame(height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityLabel("使用 Apple 登入")
            .accessibilityHint("點擊以使用 Apple ID 登入")

            Button {
                Task { await viewModel.signInWithGoogle() }
            } label: {
                HStack(spacing: Spacing.sm) {
                    Text("G")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#EA4335"))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white))

                    Text("使用 Google 登入")
                        .font(Typography.titleSmall)
                        .foregroundStyle(Theme.textPrimary)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Spacing.md)
                .frame(height: 54)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Theme.backgroundSecondary)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Theme.textTertiary.opacity(0.35), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("使用 Google 登入")
            .accessibilityHint("點擊以使用 Google 帳號登入")
            
            Text("登入即表示您同意服務條款和隱私政策")
                .font(Typography.labelSmall)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
        }
    }
    
    // MARK: - Loading Overlay
    
    private var loadingOverlay: some View {
        ZStack {
            NNOverlayBackground(opacity: 0.5)
            
            NNCard {
                VStack(spacing: Spacing.sm) {
                    ProgressView()
                        .tint(Theme.accent)
                    
                    Text("登入中...")
                        .font(Typography.bodyMedium)
                        .foregroundStyle(Theme.textPrimary)
                }
            }
            .frame(width: 120)
        }
    }
    
    // MARK: - Actions
    
    private func handleSignInResult(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            guard let appleIDCredential = auth.credential as? ASAuthorizationAppleIDCredential else {
                Logger.error("Invalid credential type", category: .auth)
                viewModel.error = .signInFailed("無法取得 Apple ID 憑證")
                viewModel.showError = true
                return
            }
            
            let rawNonce = NonceManager.shared.getCurrentNonce()
            NonceManager.shared.clearNonce()
            
            let credential = AppleIDCredential(
                userIdentifier: appleIDCredential.user,
                fullName: appleIDCredential.fullName,
                email: appleIDCredential.email,
                identityToken: appleIDCredential.identityToken,
                authorizationCode: appleIDCredential.authorizationCode,
                rawNonce: rawNonce
            )
            
            Task {
                await viewModel.signInWithApple(credential: credential)
            }
            
        case .failure(let error):
            Logger.error(error, message: "Sign in with Apple failed", category: .auth)
            viewModel.error = .signInFailed(error.localizedDescription)
            viewModel.showError = true
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    let viewModel = AuthViewModel(
        appleSignInUseCase: SignInWithAppleUseCase(authRepository: MockAuthRepository()),
        googleSignInUseCase: SignInWithGoogleUseCase(authRepository: MockAuthRepository()),
        googleSignInProvider: MockGoogleSignInProvider()
    )
    return WelcomeView(viewModel: viewModel)
}

private final class MockAuthRepository: AuthRepository, @unchecked Sendable {
    func signInWithApple(credential: AppleIDCredential) async throws -> User {
        .mock()
    }
    func signInWithGoogle(credential: GoogleIDCredential) async throws -> User {
        .mock()
    }
    func signOut() async throws {}
    func getCurrentUser() async -> User? { nil }
    func observeAuthState() -> AsyncStream<User?> { AsyncStream { _ in } }
    func updateUser(_ user: User) async throws {}
    func deleteAccount() async throws {}
}

@MainActor
private final class MockGoogleSignInProvider: GoogleSignInProvider {
    func signIn() async throws -> GoogleIDCredential {
        GoogleIDCredential(
            userIdentifier: "mock_google_user",
            email: "mock@example.com",
            idToken: "mock-id-token",
            accessToken: "mock-access-token"
        )
    }
}
#endif
