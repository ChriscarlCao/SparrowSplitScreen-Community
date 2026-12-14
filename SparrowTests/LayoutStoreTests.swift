import Foundation
import XCTest

final class LayoutStoreTests: XCTestCase {
    func testCommunityStartsFreshAndPersistsWithoutTouchingLegacyStore() throws {
        let support = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: support) }

        let legacy = support.appendingPathComponent("Sparrow", isDirectory: true)
        try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: false)
        let legacyLayouts = legacy.appendingPathComponent("layouts.json")
        let legacySettings = legacy.appendingPathComponent("settings.json")
        var oldSettings = AppSettings()
        oldSettings.gap = 24
        oldSettings.launchAtLogin = true
        let encoder = JSONEncoder()
        let originalLayouts = try encoder.encode([
            "legacy-display": ScreenLayout(displayUUID: "legacy-display", displayName: "Legacy", zones: [])
        ])
        let originalSettings = try encoder.encode(oldSettings)
        try originalLayouts.write(to: legacyLayouts)
        try originalSettings.write(to: legacySettings)

        let community = LayoutStore(applicationSupportDirectory: support)
        XCTAssertEqual(community.storageFolder, support.appendingPathComponent("SparrowSplitScreen Community", isDirectory: true))
        XCTAssertTrue(community.layouts.isEmpty)
        XCTAssertEqual(community.settings, AppSettings())

        var newSettings = AppSettings()
        newSettings.gap = 12
        newSettings.hasOnboarded = true
        let newLayouts = [
            "community-display": ScreenLayout(
                displayUUID: "community-display", displayName: "Community", zones: [])
        ]
        community.saveSettings(newSettings)
        community.saveLayouts(newLayouts)
        community.flush()

        let relaunched = LayoutStore(applicationSupportDirectory: support)
        XCTAssertEqual(relaunched.settings, newSettings)
        XCTAssertEqual(relaunched.layouts, newLayouts)
        XCTAssertEqual(try Data(contentsOf: legacyLayouts), originalLayouts)
        XCTAssertEqual(try Data(contentsOf: legacySettings), originalSettings)
        XCTAssertEqual(try Set(FileManager.default.contentsOfDirectory(atPath: legacy.path)), ["layouts.json", "settings.json"])
    }
}
