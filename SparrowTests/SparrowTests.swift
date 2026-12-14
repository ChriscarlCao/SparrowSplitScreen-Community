import AppKit
import Carbon.HIToolbox
import XCTest

final class NormalizedRectTests: XCTestCase {
    func testMapsIntoVisibleFrame() {
        let frame = CGRect(x: 100, y: 50, width: 1000, height: 800)
        let normalized = NormalizedRect(x: 0.5, y: 0.25, width: 0.25, height: 0.5)
        let rect = normalized.rect(in: frame)
        XCTAssertEqual(rect, CGRect(x: 600, y: 250, width: 250, height: 400))
    }

    func testRoundTripThroughFrame() {
        let frame = CGRect(x: -1440, y: 0, width: 1440, height: 900)
        let original = CGRect(x: -1200, y: 120, width: 600, height: 500)
        let normalized = NormalizedRect.from(original, in: frame)
        XCTAssertEqual(normalized.rect(in: frame).origin.x, original.origin.x, accuracy: 0.001)
        XCTAssertEqual(normalized.rect(in: frame).origin.y, original.origin.y, accuracy: 0.001)
        XCTAssertEqual(normalized.rect(in: frame).width, original.width, accuracy: 0.001)
        XCTAssertEqual(normalized.rect(in: frame).height, original.height, accuracy: 0.001)
    }

    func testClampKeepsRectOnScreen() {
        let clamped = NormalizedRect(x: -0.4, y: 1.2, width: 0.5, height: 0.1).clamped
        XCTAssertEqual(clamped.x, 0)
        XCTAssertEqual(clamped.y, 0.9, accuracy: 0.0001)
        XCTAssertEqual(clamped.width, 0.5)
        XCTAssertEqual(clamped.height, 0.1)
    }

    func testClampEnforcesMinimumSize() {
        let clamped = NormalizedRect(x: 0.5, y: 0.5, width: 0.001, height: 0.001).clamped
        XCTAssertEqual(clamped.width, 0.04)
        XCTAssertEqual(clamped.height, 0.04)
        XCTAssertLessThanOrEqual(clamped.x + clamped.width, 1)
        XCTAssertLessThanOrEqual(clamped.y + clamped.height, 1)
    }

    func testClampRepairsNonFiniteValues() {
        let clamped = NormalizedRect(x: .nan, y: .infinity, width: .nan, height: .infinity).clamped
        XCTAssertEqual(clamped.x, 0)
        XCTAssertEqual(clamped.y, 0)
        XCTAssertEqual(clamped.width, 0.04)
        XCTAssertEqual(clamped.height, 1)
    }

    func testDegenerateFrameFallsBackToFullScreen() {
        let normalized = NormalizedRect.from(CGRect(x: 10, y: 10, width: 5, height: 5), in: .zero)
        XCTAssertEqual(normalized, NormalizedRect(x: 0, y: 0, width: 1, height: 1))
    }

    func testSummaryReportsPercentages() {
        XCTAssertEqual(NormalizedRect(x: 0, y: 0, width: 0.62, height: 1).summary, "62 × 100%")
    }
}

final class LayoutTemplateTests: XCTestCase {
    func testEveryTemplateHasValidZones() {
        for template in LayoutTemplate.allCases {
            let zones = template.makeZones()
            XCTAssertFalse(zones.isEmpty, "\(template) should have at least one zone")
            for zone in zones {
                let rect = zone.rect
                XCTAssertGreaterThanOrEqual(rect.x, 0, "\(template) x")
                XCTAssertGreaterThanOrEqual(rect.y, 0, "\(template) y")
                XCTAssertLessThanOrEqual(rect.x + rect.width, 1.0001, "\(template) right edge")
                XCTAssertLessThanOrEqual(rect.y + rect.height, 1.0001, "\(template) bottom edge")
                XCTAssertEqual(rect, rect.clamped, "\(template) zone should already be clamped")
            }
        }
    }

    func testExpectedZoneCounts() {
        XCTAssertEqual(LayoutTemplate.halves.makeZones().count, 2)
        XCTAssertEqual(LayoutTemplate.thirds.makeZones().count, 3)
        XCTAssertEqual(LayoutTemplate.mainStack.makeZones().count, 3)
        XCTAssertEqual(LayoutTemplate.quad.makeZones().count, 4)
        XCTAssertEqual(LayoutTemplate.six.makeZones().count, 6)
        XCTAssertEqual(LayoutTemplate.fourColumns.makeZones().count, 4)
        XCTAssertEqual(LayoutTemplate.dashboard.makeZones().count, 4)
        XCTAssertEqual(LayoutTemplate.stageManager.makeZones().count, 1)
    }

    func testMainStackCoversTheScreen() {
        let zones = LayoutTemplate.mainStack.makeZones()
        let area = zones.reduce(CGFloat.zero) { $0 + $1.rect.width * $1.rect.height }
        XCTAssertEqual(area, 1, accuracy: 0.0001)
    }

    func testStageManagerReservesTheStrip() {
        let zones = LayoutTemplate.stageManager.makeZones()
        XCTAssertEqual(zones.count, 1)
        XCTAssertEqual(zones[0].rect.x, 0.155, accuracy: 0.0001)
        XCTAssertEqual(zones[0].rect.width, 0.845, accuracy: 0.0001)
        XCTAssertEqual(zones[0].rect.x + zones[0].rect.width, 1.0, accuracy: 0.0001)
        XCTAssertEqual(zones[0].rect.height, 1.0, accuracy: 0.0001)
    }

    func testZoneColorsCycle() {
        let zones = LayoutTemplate.six.makeZones()
        XCTAssertEqual(zones[0].colorHex, ZonePalette.hexes[0])
        XCTAssertEqual(zones[4].colorHex, ZonePalette.hexes[4])
    }

    func testPaletteWrapsBothDirections() {
        XCTAssertEqual(ZonePalette.hex(at: 9), ZonePalette.hexes[0])
        XCTAssertEqual(ZonePalette.hex(at: -1), ZonePalette.hexes.last)
    }
}

final class ScreenLayoutTests: XCTestCase {
    private func makeLayout() -> ScreenLayout {
        ScreenLayout(
            displayUUID: "abc-123",
            displayName: "Studio Display",
            zones: LayoutTemplate.thirds.makeZones()
        )
    }

    func testZoneLookupIsOneBased() {
        let layout = makeLayout()
        XCTAssertEqual(layout.zone(at: 1)?.name, "Left")
        XCTAssertEqual(layout.zone(at: 3)?.name, "Right")
        XCTAssertNil(layout.zone(at: 0))
        XCTAssertNil(layout.zone(at: 4))
    }

    func testIndexLookup() {
        let layout = makeLayout()
        let zone = layout.zones[1]
        XCTAssertEqual(layout.index(of: zone.id), 1)
        XCTAssertNil(layout.index(of: UUID()))
    }

    func testCodableRoundTripKeepsIdentity() throws {
        let layout = makeLayout()
        let data = try JSONEncoder().encode(layout)
        let decoded = try JSONDecoder().decode(ScreenLayout.self, from: data)
        XCTAssertEqual(decoded.displayUUID, layout.displayUUID)
        XCTAssertEqual(decoded.zones.map(\.id), layout.zones.map(\.id))
        XCTAssertEqual(decoded.zones.map(\.name), layout.zones.map(\.name))
    }
}

final class KeyBindingTests: XCTestCase {
    func testDisplayStringOrdersModifiers() {
        let binding = KeyBinding(keyCode: 20, modifiers: [.command, .shift, .option, .control])
        XCTAssertEqual(binding.displayString, "⌃⌥⇧⌘3")
    }

    func testCarbonModifiersMatchCarbonConstants() {
        let binding = KeyBinding(keyCode: 20, modifiers: [.control, .option, .shift, .command])
        let expected = UInt32(controlKey) | UInt32(optionKey) | UInt32(shiftKey) | UInt32(cmdKey)
        XCTAssertEqual(binding.carbonModifiers, expected)
    }

    func testDefaultSlotBindingsAreControlOptionDigits() {
        XCTAssertEqual(BindingTarget.slot(1).defaultBinding?.keyCode, 18)
        XCTAssertEqual(BindingTarget.slot(3).defaultBinding?.keyCode, 20)
        XCTAssertEqual(BindingTarget.slot(9).defaultBinding?.keyCode, 25)
        XCTAssertNil(BindingTarget.slot(10).defaultBinding)
        XCTAssertEqual(BindingTarget.slot(3).defaultBinding?.displayString, "⌃⌥3")
    }

    func testCodableRoundTrip() throws {
        let binding = KeyBinding(keyCode: 49, modifiers: [.control, .option])
        let data = try JSONEncoder().encode(binding)
        let decoded = try JSONDecoder().decode(KeyBinding.self, from: data)
        XCTAssertEqual(decoded, binding)
    }

    func testEventCaptureRequiresCommandModifier() {
        let plain = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "1",
            charactersIgnoringModifiers: "1",
            isARepeat: false,
            keyCode: 18
        )
        XCTAssertNotNil(plain)
        if let plain { XCTAssertNil(KeyBinding.from(event: plain)) }

        let chord = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.control, .option],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "1",
            charactersIgnoringModifiers: "1",
            isARepeat: false,
            keyCode: 18
        )
        XCTAssertNotNil(chord)
        if let chord {
            XCTAssertEqual(KeyBinding.from(event: chord)?.displayString, "⌃⌥1")
        }
    }

    func testFunctionKeysAreRecordableWithoutModifiers() {
        XCTAssertTrue(KeyCodeNames.isFunctionKey(122)) // F1
        XCTAssertTrue(KeyCodeNames.isFunctionKey(97))  // F6
        XCTAssertTrue(KeyCodeNames.isFunctionKey(113)) // F15
        XCTAssertFalse(KeyCodeNames.isFunctionKey(18)) // 1

        let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: 97
        )
        XCTAssertNotNil(event)
        if let event {
            XCTAssertEqual(KeyBinding.from(event: event)?.displayString, "F6")
        }
    }

    func testRecorderCombinesHeldModifiers() {
        let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.control],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "k",
            charactersIgnoringModifiers: "k",
            isARepeat: false,
            keyCode: 40
        )
        XCTAssertNotNil(event)
        if let event {
            let binding = KeyBinding.from(event: event, including: [.option, .shift])
            XCTAssertEqual(binding?.displayString, "⌃⌥⇧K")
            XCTAssertEqual(binding?.modifiers, NSEvent.ModifierFlags([.control, .option, .shift]).rawValue)
        }
    }

    func testFourModifierDisplay() {
        let binding = KeyBinding(keyCode: 40, modifiers: [.control, .option, .shift, .command])
        XCTAssertEqual(binding.displayString, "⌃⌥⇧⌘K")
    }

    func testUnnamedKeyCodeIsRejectedByRecorder() {
        let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: 200
        )
        XCTAssertNotNil(event)
        if let event { XCTAssertNil(KeyBinding.from(event: event)) }
    }
}

final class AppSettingsTests: XCTestCase {
    func testFreshSettingsUseDefaults() {
        let settings = AppSettings()
        XCTAssertEqual(settings.theme, .system)
        XCTAssertEqual(settings.gap, 6)
        XCTAssertEqual(settings.binding(for: .slot(1))?.displayString, "⌃⌥1")
        XCTAssertEqual(settings.binding(for: .action(.showZones))?.displayString, "⌃⌥Space")
    }

    func testOverrideAndClear() {
        var settings = AppSettings()
        let custom = KeyBinding(keyCode: 0, modifiers: [.control, .option])
        settings.setBinding(custom, for: .slot(1))
        XCTAssertEqual(settings.binding(for: .slot(1)), custom)

        settings.setBinding(nil, for: .slot(1))
        XCTAssertNil(settings.binding(for: .slot(1)))
        XCTAssertTrue(settings.disabledBindings.contains(BindingTarget.slot(1).storageKey))
    }

    func testResetRestoresDefaults() {
        var settings = AppSettings()
        settings.setBinding(nil, for: .slot(2))
        settings.setBinding(KeyBinding(keyCode: 0, modifiers: [.command]), for: .action(.openEditor))
        settings.resetShortcuts()
        XCTAssertEqual(settings.binding(for: .slot(2))?.keyCode, 19)
        XCTAssertEqual(settings.binding(for: .action(.openEditor))?.keyCode, 14)
        XCTAssertTrue(settings.disabledBindings.isEmpty)
    }

    func testConflictFindsTheOtherTarget() {
        var settings = AppSettings()
        let nextZone = KeyBinding(keyCode: 124, modifiers: [.control, .option])
        let conflict = settings.conflict(for: nextZone, excluding: .slot(1))
        XCTAssertEqual(conflict, .action(.nextZone))
        XCTAssertNil(settings.conflict(for: nextZone, excluding: .action(.nextZone)))
    }

    func testEffectiveBindingsCoverEveryTargetByDefault() {
        let settings = AppSettings()
        XCTAssertEqual(settings.effectiveBindings.count, BindingTarget.all.count)
    }

    func testDecodingOldSettingsUsesDefaultsAndSkipsDisabled() throws {
        let json = Data("{\"gap\": 12}".utf8)
        var settings = try JSONDecoder().decode(AppSettings.self, from: json)
        XCTAssertEqual(settings.gap, 12)
        XCTAssertEqual(settings.zoneTarget, .focusedWindow)
        settings.setBinding(nil, for: .slot(4))
        XCTAssertNil(settings.binding(for: .slot(4)))
    }

    func testSettingsCodableRoundTrip() throws {
        var settings = AppSettings()
        settings.theme = .dracula
        settings.gap = 14
        settings.zoneTarget = .pointer
        settings.setBinding(KeyBinding(keyCode: 15, modifiers: [.command, .option]), for: .action(.undoMove))
        settings.setBinding(nil, for: .slot(9))
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded, settings)
    }
}

final class DisplayRegistryTests: XCTestCase {
    private func display(
        uuid: String,
        frame: CGRect,
        primary: Bool = false
    ) -> DisplayInfo {
        DisplayInfo(
            displayID: 1,
            uuid: uuid,
            name: uuid,
            frame: frame,
            visibleFrame: frame,
            isPrimary: primary,
            isBuiltIn: false
        )
    }

    func testOrderingPutsPrimaryFirstThenLeftToRight() {
        let left = display(uuid: "left", frame: CGRect(x: -1920, y: 0, width: 1920, height: 1080))
        let main = display(uuid: "main", frame: CGRect(x: 0, y: 0, width: 2560, height: 1440), primary: true)
        let right = display(uuid: "right", frame: CGRect(x: 2560, y: 0, width: 1920, height: 1080))
        let ordered = DisplayRegistry.ordered([right, left, main])
        XCTAssertEqual(ordered.map(\.uuid), ["main", "left", "right"])
    }

    func testContainingPrefersLargestIntersection() {
        let left = display(uuid: "left", frame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        let right = display(uuid: "right", frame: CGRect(x: 1000, y: 0, width: 1000, height: 800))
        let straddling = CGRect(x: 750, y: 100, width: 600, height: 400)
        XCTAssertEqual(DisplayRegistry.containing(straddling, in: [left, right])?.uuid, "right")
        XCTAssertEqual(DisplayRegistry.containing(CGRect(x: 100, y: 100, width: 200, height: 200), in: [left, right])?.uuid, "left")
    }

    func testContainingFallsBackToFirstDisplay() {
        let left = display(uuid: "left", frame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        let farAway = CGRect(x: 5000, y: 5000, width: 100, height: 100)
        XCTAssertEqual(DisplayRegistry.containing(farAway, in: [left])?.uuid, "left")
    }
}