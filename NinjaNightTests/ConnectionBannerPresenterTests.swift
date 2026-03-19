//
//  ConnectionBannerPresenterTests.swift
//  NinjaNightTests
//
//  對應 spec/features/connection_banner.feature
//

import XCTest
import SwiftUI
@testable import NinjaNight

final class ConnectionBannerPresenterTests: XCTestCase {

    // MARK: - shouldShow

    func testShouldShow_Disconnected_ReturnsTrue() {
        XCTAssertTrue(ConnectionBannerPresenter.shouldShow(state: .disconnected))
    }

    func testShouldShow_Reconnecting_ReturnsTrue() {
        XCTAssertTrue(ConnectionBannerPresenter.shouldShow(state: .reconnecting))
    }

    func testShouldShow_Connected_ReturnsFalse() {
        XCTAssertFalse(ConnectionBannerPresenter.shouldShow(state: .connected))
    }

    func testShouldShow_Unknown_ReturnsFalse() {
        XCTAssertFalse(ConnectionBannerPresenter.shouldShow(state: .unknown))
    }

    // MARK: - text

    func testText_Disconnected_NoQueue_ShowsWaitingMessage() {
        let text = ConnectionBannerPresenter.text(state: .disconnected, queuedCount: 0)
        XCTAssertTrue(text.contains("網路中斷"))
        XCTAssertFalse(text.contains("排隊"))
    }

    func testText_Disconnected_WithQueue_ShowsQueueCount() {
        let text = ConnectionBannerPresenter.text(state: .disconnected, queuedCount: 3)
        XCTAssertTrue(text.contains("3"))
        XCTAssertTrue(text.contains("排隊"))
    }

    func testText_Reconnecting_NoQueue_ShowsSyncMessage() {
        let text = ConnectionBannerPresenter.text(state: .reconnecting, queuedCount: 0)
        XCTAssertTrue(text.contains("同步"))
        XCTAssertFalse(text.contains("排隊"))
    }

    func testText_Reconnecting_WithQueue_ShowsQueueCount() {
        let text = ConnectionBannerPresenter.text(state: .reconnecting, queuedCount: 5)
        XCTAssertTrue(text.contains("5"))
        XCTAssertTrue(text.contains("排隊"))
    }

    func testText_Connected_ReturnsNormalMessage() {
        let text = ConnectionBannerPresenter.text(state: .connected, queuedCount: 0)
        XCTAssertFalse(text.isEmpty)
    }

    func testText_Unknown_ReturnsEmpty() {
        let text = ConnectionBannerPresenter.text(state: .unknown, queuedCount: 0)
        XCTAssertTrue(text.isEmpty)
    }

    // MARK: - icon

    func testIcon_Disconnected_UsesWifiSlash() {
        XCTAssertEqual(ConnectionBannerPresenter.icon(state: .disconnected), "wifi.slash")
    }

    func testIcon_Reconnecting_UsesArrow() {
        XCTAssertEqual(ConnectionBannerPresenter.icon(state: .reconnecting), "arrow.triangle.2.circlepath")
    }

    func testIcon_Connected_UsesWifi() {
        XCTAssertEqual(ConnectionBannerPresenter.icon(state: .connected), "wifi")
    }

    func testIcon_Unknown_UsesQuestionmark() {
        XCTAssertEqual(ConnectionBannerPresenter.icon(state: .unknown), "questionmark.circle")
    }

    // MARK: - color (smoke test: 確認各狀態回傳不同 Color)

    func testColor_AllStatesReturnDistinctValues() {
        let states: [GameConnectionState] = [.disconnected, .reconnecting, .connected, .unknown]
        let colors = states.map { ConnectionBannerPresenter.color(state: $0) }
        // 四個狀態各自對應不同顏色（取 description 比對）
        let descriptions = colors.map { "\($0)" }
        XCTAssertEqual(Set(descriptions).count, 4, "Each connection state should map to a distinct color")
    }
}
