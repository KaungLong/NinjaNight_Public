//
//  NinjaNightApp.swift
//  NinjaNight
//
//  Created by 陳彥琮 on 2026/1/23.
//

import SwiftUI
import FirebaseCore
import FirebaseCrashlytics
import FirebaseDatabase
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif

// MARK: - Firebase Bootstrap

private enum FirebaseBootstrap {
    private static var hasConfiguredFirebase = false
    private static var hasBootstrappedRemoteConfig = false

    static func bootstrapIfNeeded() {
        guard !hasConfiguredFirebase else { return }

        FirebaseApp.configure()
        configureRealtimeDatabasePersistence()
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(true)
        Logger.info("Firebase configured successfully (Crashlytics enabled)")
        hasConfiguredFirebase = true

        bootstrapRemoteConfigIfNeeded()
    }

    static func bootstrapRemoteConfigIfNeeded() {
        guard !hasBootstrappedRemoteConfig else { return }
        hasBootstrappedRemoteConfig = true

        Task.detached(priority: .utility) {
            await RemoteConfigService.shared.bootstrap()
        }
    }

    private static func configureRealtimeDatabasePersistence() {
        let database = Database.database(url: Constants.Firebase.realtimeDatabaseURL)
        database.isPersistenceEnabled = true
        Logger.database("Realtime Database persistence enabled")
    }
}

// MARK: - App Delegate

/// Firebase 初始化委託
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseBootstrap.bootstrapIfNeeded()
        return true
    }

    func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        #if canImport(GoogleSignIn)
        return GIDSignIn.sharedInstance.handle(url)
        #else
        return false
        #endif
    }
}

// MARK: - NinjaNightApp

@main
struct NinjaNightApp: App {
    
    // Register app delegate for Firebase setup
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    private let appCoordinator: AppCoordinator

    init() {
        FirebaseBootstrap.bootstrapIfNeeded()
        self.appCoordinator = try! DIContainer.shared.resolve(AppCoordinator.self)
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView(appCoordinator: appCoordinator)
        }
    }
}
