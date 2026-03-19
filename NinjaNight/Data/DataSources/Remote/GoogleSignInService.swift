//
//  GoogleSignInService.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/2/24.
//

import Foundation
import UIKit
import FirebaseCore
import GoogleSignIn

// MARK: - GoogleSignInService

/// Google Sign In 服務
@MainActor
final class GoogleSignInService: GoogleSignInProvider {

    /// 執行 Google Sign In
    func signIn() async throws -> GoogleIDCredential {
        guard let clientId = FirebaseApp.app()?.options.clientID, !clientId.isEmpty else {
            throw AuthError.signInFailed("缺少 Google Client ID，請確認 GoogleService-Info.plist 是否包含 CLIENT_ID")
        }

        guard let presentingViewController = topViewController() else {
            throw AuthError.signInFailed("找不到可用的登入視窗")
        }

        let config = GIDConfiguration(clientID: clientId)
        GIDSignIn.sharedInstance.configuration = config

        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presentingViewController)
        let googleUser = result.user

        guard let idToken = googleUser.idToken?.tokenString, !idToken.isEmpty else {
            throw AuthError.invalidCredential
        }

        let accessToken = googleUser.accessToken.tokenString
        let email = googleUser.profile?.email

        let fullName = buildFullName(
            givenName: googleUser.profile?.givenName,
            familyName: googleUser.profile?.familyName
        )

        return GoogleIDCredential(
            userIdentifier: googleUser.userID ?? email ?? UUID().uuidString,
            fullName: fullName,
            email: email,
            idToken: idToken,
            accessToken: accessToken
        )
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let root = scenes
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })?
            .rootViewController
        return root?.topPresentedViewController ?? root
    }

    private func buildFullName(givenName: String?, familyName: String?) -> PersonNameComponents? {
        guard (givenName?.isEmpty == false) || (familyName?.isEmpty == false) else {
            return nil
        }

        var components = PersonNameComponents()
        components.givenName = givenName
        components.familyName = familyName
        return components
    }
}

private extension UIViewController {
    var topPresentedViewController: UIViewController {
        if let presentedViewController {
            return presentedViewController.topPresentedViewController
        }

        if let navigationController = self as? UINavigationController,
           let visibleViewController = navigationController.visibleViewController {
            return visibleViewController.topPresentedViewController
        }

        if let tabBarController = self as? UITabBarController,
           let selectedViewController = tabBarController.selectedViewController {
            return selectedViewController.topPresentedViewController
        }

        return self
    }
}
