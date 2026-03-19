//
//  ArchitectureBoundaryTests.swift
//  NinjaNightTests
//

import XCTest

final class ArchitectureBoundaryTests: XCTestCase {

    func testFeatureViewModelsDoNotUseServiceLocator() throws {
        let matches = try files(
            under: "Features",
            matchingSuffix: "ViewModel.swift"
        ).filter { fileContains($0, needle: "DIContainer.shared") }

        XCTAssertTrue(matches.isEmpty, "ViewModels must not use DIContainer.shared: \(matches)")
    }

    func testDataRepositoriesDoNotUseServiceLocator() throws {
        let matches = try files(
            under: "Data/Repositories",
            matchingSuffix: ".swift"
        ).filter { fileContains($0, needle: "DIContainer.shared") }

        XCTAssertTrue(matches.isEmpty, "Data repositories must not use DIContainer.shared: \(matches)")
    }

    func testFeatureViewModelsDoNotImportInfraFrameworks() throws {
        let needles = ["import Firebase", "import FirebaseAuth", "import FirebaseFirestore", "import FirebaseDatabase", "import GoogleSignIn", "import AuthenticationServices"]
        let matches = try files(
            under: "Features",
            matchingSuffix: "ViewModel.swift"
        ).filter { url in
            needles.contains { fileContains(url, needle: $0) }
        }

        XCTAssertTrue(matches.isEmpty, "Feature ViewModels must stay infra-free: \(matches)")
    }

    func testGameOrchestrationObjectsDoNotLiveUnderFeatureViewModels() throws {
        let forbiddenFilenames = Set([
            "CardActionHandler.swift",
            "DraftHandler.swift",
            "GameStateHandler.swift",
            "InteractionHandler.swift",
            "MockPlayerCoordinator.swift",
            "PresenceCoordinator.swift",
            "SubmissionHandler.swift",
            "ActionExecutionManager.swift",
            "PhaseTransitionCoordinator.swift",
            "HostPhaseCoordinator.swift",
        ])

        let matches = try files(
            under: "Features/Game/ViewModels",
            matchingSuffix: ".swift"
        ).filter { forbiddenFilenames.contains($0.lastPathComponent) }

        XCTAssertTrue(
            matches.isEmpty,
            "Game orchestration objects should live in Application/Game, not Features/Game/ViewModels: \(matches)"
        )
    }

    func testFirebaseGameInfraHelpersDoNotLiveUnderFeatureServices() throws {
        let forbiddenFilenames = Set([
            "ConnectionCoordinator.swift",
            "DisconnectedTakeoverCoordinator.swift",
            "DiscardPileService.swift",
            "FirebaseGameLogService.swift",
            "GameSubmissionService.swift",
            "GameSummaryLogger.swift",
            "HonorTokenService.swift",
            "HonorTokenAwardHandler.swift",
            "HonorTokenRefreshService.swift",
            "HostControlObserver.swift",
            "InteractionRequestHandler.swift",
            "GameChatService.swift",
            "GameStateApplicator.swift",
            "GameStateManager.swift",
            "PlayerPublicDataSync.swift",
            "PresenceEventHandler.swift",
            "SubmissionOutboxStore.swift",
        ])

        let matches = try files(
            under: "Features/Game/Services",
            matchingSuffix: ".swift"
        ).filter { forbiddenFilenames.contains($0.lastPathComponent) }

        XCTAssertTrue(
            matches.isEmpty,
            "Firebase game infrastructure helpers should live in Data, not Features/Game/Services: \(matches)"
        )
    }

    func testLobbyViewDoesNotOwnSheetNavigationState() throws {
        let lobbyView = repoRoot.appendingPathComponent("Features/Lobby/Views/LobbyView.swift")
        let forbiddenNeedles = [
            "@State private var showCreateRoom",
            "@State private var showJoinRoom",
            "@State private var showSettings",
        ]

        let matches = forbiddenNeedles.filter { fileContains(lobbyView, needle: $0) }
        XCTAssertTrue(
            matches.isEmpty,
            "Lobby sheet state should be owned by the coordinator, not LobbyView: \(matches)"
        )
    }

    func testGameViewModelDoesNotConstructApplicationHelpersInline() throws {
        let gameViewModel = repoRoot.appendingPathComponent("Features/Game/ViewModels/GameViewModel.swift")
        let forbiddenNeedles = [
            "= GameStateHandler(",
            "= CardActionHandler()",
            "= InteractionHandler(",
            "= HonorTokenAwardHandler()",
            "= GameSummaryLogger()",
            "= HostControlObserver()",
            "= GameSubmissionService()",
            "= HonorTokenRefreshService()",
            "= MockPlayerCoordinator()",
            "= PresenceCoordinator(",
        ]

        let matches = forbiddenNeedles.filter { fileContains(gameViewModel, needle: $0) }
        XCTAssertTrue(
            matches.isEmpty,
            "GameViewModel should receive runtime/application helpers via injection: \(matches)"
        )
    }

    func testFeatureAssembliesDoNotRegisterDataSources() throws {
        let forbiddenNeedles = [
            "container.register(RealtimeDatabaseService.self)",
            "container.register(FirestoreService.self)",
            "container.register(FirestoreUserService.self)",
            "container.register(FirebaseAuthService.self)",
        ]

        let matches = try files(
            under: "App/DI/FeatureAssemblies",
            matchingSuffix: ".swift"
        ).filter { url in
            forbiddenNeedles.contains { fileContains(url, needle: $0) }
        }

        XCTAssertTrue(
            matches.isEmpty,
            "Feature assemblies should compose features, not register data sources: \(matches)"
        )
    }

    func testContentViewDoesNotOwnFeatureSceneContainers() throws {
        let contentView = repoRoot.appendingPathComponent("ContentView.swift")
        let forbiddenNeedles = [
            "struct WaitingRoomViewContainer",
            "struct GameViewContainer",
        ]

        let matches = forbiddenNeedles.filter { fileContains(contentView, needle: $0) }
        XCTAssertTrue(
            matches.isEmpty,
            "ContentView should remain a root shell and avoid feature scene containers: \(matches)"
        )
    }

    func testHeartbeatServiceDoesNotUseServiceLocator() throws {
        let heartbeatService = repoRoot.appendingPathComponent("Core/Services/HeartbeatService.swift")

        XCTAssertFalse(
            fileContains(heartbeatService, needle: "DIContainer.shared"),
            "HeartbeatService should receive dependencies via injection instead of DIContainer.shared"
        )
    }

    func testMockPlayerServiceDoesNotUseServiceLocator() throws {
        let mockPlayerService = repoRoot.appendingPathComponent("Core/Testing/MockPlayerService.swift")

        XCTAssertFalse(
            fileContains(mockPlayerService, needle: "DIContainer.shared"),
            "MockPlayerService should receive FirestoreService via injection instead of DIContainer.shared"
        )
    }

    func testAppCoordinatorDoesNotUsePreviewServiceLocator() throws {
        let appCoordinator = repoRoot.appendingPathComponent("App/AppCoordinator.swift")

        XCTAssertFalse(
            fileContains(appCoordinator, needle: "DIContainer.shared"),
            "AppCoordinator should not fall back to DIContainer.shared, even in preview/debug code"
        )
    }

    func testLegacyGameSyncServiceProtocolNameIsGone() throws {
        let matches = try files(
            under: ".",
            matchingSuffix: ".swift"
        ).filter { fileContains($0, needle: "GameSyncServiceProtocol") }

        XCTAssertTrue(
            matches.isEmpty,
            "Legacy GameSyncServiceProtocol references should be removed in favor of GameSessionGateway: \(matches)"
        )
    }

    func testDomainEngineDoesNotDependOnGameSessionGateway() throws {
        let matches = try files(
            under: "Domain/Engine",
            matchingSuffix: ".swift"
        ).filter { fileContains($0, needle: "GameSessionGateway") }

        XCTAssertTrue(
            matches.isEmpty,
            "Domain engine should depend on GamePhaseRuntime instead of the outer GameSessionGateway: \(matches)"
        )
    }

    func testApplicationLayerDoesNotImportSwiftUI() throws {
        let matches = try files(
            under: "Application",
            matchingSuffix: ".swift"
        ).filter { fileContains($0, needle: "import SwiftUI") }

        XCTAssertTrue(
            matches.isEmpty,
            "Application layer should not import SwiftUI: \(matches)"
        )
    }

    func testGameViewModelLifecycleDoesNotOwnSessionWiring() throws {
        let lifecycleFile = repoRoot.appendingPathComponent("Features/Game/ViewModels/GameViewModel+Lifecycle.swift")
        let forbiddenNeedles = [
            "connectionCoordinator.configure(",
            "hostControlObserver.configure(",
            "counterCardService.configure(",
            "presenceCoordinator.startObservingPublicPlayers(",
            "presenceCoordinator.startObservingPresence(",
            "ensureHostControlInitialized(",
        ]

        let matches = forbiddenNeedles.filter { fileContains(lifecycleFile, needle: $0) }
        XCTAssertTrue(
            matches.isEmpty,
            "GameViewModel lifecycle should delegate session wiring to GameSessionFacade/session runtime: \(matches)"
        )
    }

    func testWaitingRoomViewDoesNotDirectlyNavigateToGame() throws {
        let waitingRoomView = repoRoot.appendingPathComponent("Features/Room/Views/WaitingRoomView.swift")
        let forbiddenNeedles = [
            "if let gameId = await viewModel.startGame()",
            "onGameStart?(gameId)",
        ]

        let matches = forbiddenNeedles.filter { fileContains(waitingRoomView, needle: $0) }
        XCTAssertTrue(
            matches.isEmpty,
            "WaitingRoomView should only trigger the start intent; coordinator-driven room observation should own Game navigation: \(matches)"
        )
    }

    private func files(under relativePath: String, matchingSuffix suffix: String) throws -> [URL] {
        let root = repoRoot.appendingPathComponent(relativePath)
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else {
            throw XCTSkip("Could not enumerate \(root.path)")
        }

        return enumerator.compactMap { $0 as? URL }.filter { $0.path.hasSuffix(suffix) }
    }

    private func fileContains(_ url: URL, needle: String) -> Bool {
        guard let contents = try? String(contentsOf: url, encoding: .utf8) else { return false }
        return contents.contains(needle)
    }

    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NinjaNight")
    }
}
