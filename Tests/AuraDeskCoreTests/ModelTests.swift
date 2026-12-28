import XCTest
@testable import AuraDeskCore

final class ModelTests: XCTestCase {

    func testStateCodableRoundTrip() throws {
        var state = AppState()
        state.settings.boxIconSize = 64
        state.settings.boxTheme = .dark
        state.settings.nameDisplayMode = .full
        state.desktopIconsOriginalValue = true
        let item = BoxItem(path: "/Users/example/Desktop/a.pdf")
        var box = BoxModel(title: "工作", x: 100, y: 200, width: 320, height: 280, items: [item])
        box.autoCollapse = true
        box.titlePosition = .bottom
        box.idleVisibility = 0.6
        box.autoCategory = "文档"
        state.boxes = [box]

        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(AppState.self, from: data)
        XCTAssertEqual(decoded, state)
        XCTAssertEqual(decoded.boxes.first?.items.first?.path, "/Users/example/Desktop/a.pdf")
        XCTAssertEqual(decoded.desktopIconsOriginalValue, true)
    }

    func testSettingsSanitizeClampsValues() {
        var settings = AppSettings()
        settings.boxIconSize = 1000
        settings.boxBackgroundOpacity = -5
        settings.boxLabelTextSize = 100
        settings.snapThreshold = 3
        settings.boxIconGapX = 12.4
        settings.sanitize()
        XCTAssertEqual(settings.boxIconSize, 96)
        XCTAssertEqual(settings.boxBackgroundOpacity, 0)
        XCTAssertEqual(settings.boxLabelTextSize, 16)
        XCTAssertEqual(settings.snapThreshold, 8)
        XCTAssertEqual(settings.boxIconGapX, 12)
    }

    func testResetAppearanceKeepsIntegrationSettings() {
        var settings = AppSettings()
        settings.boxTheme = .dark
        settings.boxIconSize = 80
        settings.boxCornerRadius = 2
        settings.hideDesktopIcons = true
        settings.launchAtLogin = true
        settings.resetAppearance()
        XCTAssertEqual(settings.boxTheme, .system)
        XCTAssertEqual(settings.boxIconSize, 52)
        XCTAssertEqual(settings.boxCornerRadius, 14)
        XCTAssertTrue(settings.hideDesktopIcons)
        XCTAssertTrue(settings.launchAtLogin)
    }

    func testBoxFrame() {
        let box = BoxModel(title: "测试", x: 10, y: 20, width: 300, height: 200)
        XCTAssertEqual(box.frame, CGRect(x: 10, y: 20, width: 300, height: 200))
    }
}