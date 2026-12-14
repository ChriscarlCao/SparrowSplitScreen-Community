import AppKit
import SwiftUI

/// A rectangle stored relative to a screen's visible frame, with a
/// top-left origin. Normalised storage means a layout survives resolution
/// changes and display scaling.
struct NormalizedRect: Codable, Hashable {
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var height: CGFloat

    init(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    func rect(in frame: CGRect) -> CGRect {
        CGRect(
            x: frame.minX + x * frame.width,
            y: frame.minY + y * frame.height,
            width: width * frame.width,
            height: height * frame.height
        )
    }

    static func from(_ rect: CGRect, in frame: CGRect) -> NormalizedRect {
        guard frame.width > 0, frame.height > 0 else { return NormalizedRect(x: 0, y: 0, width: 1, height: 1) }
        return NormalizedRect(
            x: (rect.minX - frame.minX) / frame.width,
            y: (rect.minY - frame.minY) / frame.height,
            width: rect.width / frame.width,
            height: rect.height / frame.height
        )
    }

    var clamped: NormalizedRect {
        let minWidth: CGFloat = 0.04
        let minHeight: CGFloat = 0.04
        var width = min(max(self.width, minWidth), 1)
        var height = min(max(self.height, minHeight), 1)
        var x = min(max(self.x, 0), 1 - width)
        var y = min(max(self.y, 0), 1 - height)
        if !x.isFinite { x = 0 }
        if !y.isFinite { y = 0 }
        if !width.isFinite { width = minWidth }
        if !height.isFinite { height = minHeight }
        width = min(max(width, minWidth), 1)
        height = min(max(height, minHeight), 1)
        x = min(max(x, 0), 1 - width)
        y = min(max(y, 0), 1 - height)
        return NormalizedRect(x: x, y: y, width: width, height: height)
    }

    var center: CGPoint { CGPoint(x: x + width / 2, y: y + height / 2) }

    var summary: String {
        String(format: "%.0f × %.0f%%", width * 100, height * 100)
    }
}

/// A fixed region on one display.
struct Zone: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var rect: NormalizedRect
    var colorHex: String

    var color: NSColor { NSColor(Color(hex: colorHex)).usingColorSpace(.sRGB) ?? .systemBlue }
}

/// The zone set remembered for one physical display, keyed by the display's
/// stable CoreGraphics UUID.
struct ScreenLayout: Codable, Hashable {
    var displayUUID: String
    var displayName: String
    var zones: [Zone]
    var updatedAt: Date = Date()

    var id: String { displayUUID }

    func zone(at slot: Int) -> Zone? {
        guard slot >= 1, slot <= zones.count else { return nil }
        return zones[slot - 1]
    }

    func index(of zoneID: UUID) -> Int? {
        zones.firstIndex(where: { $0.id == zoneID })
    }
}

/// Zone colour palette — the same nine tile hues Droppy Code's settings use.
enum ZonePalette {
    static let hexes: [String] = [
        "5B8DEF", "F2994A", "27AE60", "BB6BD9", "EB5757",
        "2D9CDB", "F2C94C", "56CCF2", "9B51E0",
    ]

    static func hex(at index: Int) -> String {
        guard !hexes.isEmpty else { return "5B8DEF" }
        return hexes[((index % hexes.count) + hexes.count) % hexes.count]
    }
}

/// Starter arrangements. A template replaces the zone set on one display;
/// the layout is stored per display afterwards, so every screen keeps its
/// own arrangement.
enum LayoutTemplate: String, CaseIterable, Identifiable, Codable {
    case halves
    case golden
    case thirds
    case mainStack
    case mainSidebar
    case quad
    case six
    case fourColumns
    case dashboard
    case stageManager

    var id: String { rawValue }

    var title: String {
        switch self {
        case .halves: return L10n.t("Halves")
        case .golden: return L10n.t("Golden split")
        case .thirds: return L10n.t("Thirds")
        case .mainStack: return L10n.t("Main + stack")
        case .mainSidebar: return L10n.t("Main + sidebar")
        case .quad: return L10n.t("Quad")
        case .six: return L10n.t("Six")
        case .fourColumns: return L10n.t("Four columns")
        case .dashboard: return L10n.t("Dashboard")
        case .stageManager: return L10n.t("Stage Manager")
        }
    }

    var zones: [(name: String, rect: NormalizedRect)] {
        switch self {
        case .halves:
            return [
                ("Left", .init(x: 0, y: 0, width: 0.5, height: 1)),
                ("Right", .init(x: 0.5, y: 0, width: 0.5, height: 1)),
            ]
        case .golden:
            return [
                ("Golden main", .init(x: 0, y: 0, width: 0.618, height: 1)),
                ("Golden side", .init(x: 0.618, y: 0, width: 0.382, height: 1)),
            ]
        case .thirds:
            return [
                ("Left", .init(x: 0, y: 0, width: 1.0 / 3, height: 1)),
                ("Center", .init(x: 1.0 / 3, y: 0, width: 1.0 / 3, height: 1)),
                ("Right", .init(x: 2.0 / 3, y: 0, width: 1.0 / 3, height: 1)),
            ]
        case .mainStack:
            return [
                ("Main", .init(x: 0, y: 0, width: 0.62, height: 1)),
                ("Top right", .init(x: 0.62, y: 0, width: 0.38, height: 0.5)),
                ("Bottom right", .init(x: 0.62, y: 0.5, width: 0.38, height: 0.5)),
            ]
        case .mainSidebar:
            return [
                ("Main", .init(x: 0, y: 0, width: 0.72, height: 1)),
                ("Sidebar", .init(x: 0.72, y: 0, width: 0.28, height: 1)),
            ]
        case .quad:
            return [
                ("Top left", .init(x: 0, y: 0, width: 0.5, height: 0.5)),
                ("Top right", .init(x: 0.5, y: 0, width: 0.5, height: 0.5)),
                ("Bottom left", .init(x: 0, y: 0.5, width: 0.5, height: 0.5)),
                ("Bottom right", .init(x: 0.5, y: 0.5, width: 0.5, height: 0.5)),
            ]
        case .six:
            return [
                ("Top left", .init(x: 0, y: 0, width: 1.0 / 3, height: 0.5)),
                ("Top center", .init(x: 1.0 / 3, y: 0, width: 1.0 / 3, height: 0.5)),
                ("Top right", .init(x: 2.0 / 3, y: 0, width: 1.0 / 3, height: 0.5)),
                ("Bottom left", .init(x: 0, y: 0.5, width: 1.0 / 3, height: 0.5)),
                ("Bottom center", .init(x: 1.0 / 3, y: 0.5, width: 1.0 / 3, height: 0.5)),
                ("Bottom right", .init(x: 2.0 / 3, y: 0.5, width: 1.0 / 3, height: 0.5)),
            ]
        case .fourColumns:
            return (0..<4).map { index in
                ("Column \(index + 1)", .init(x: CGFloat(index) / 4, y: 0, width: 0.25, height: 1))
            }
        case .dashboard:
            return [
                ("Overview", .init(x: 0, y: 0, width: 1, height: 0.45)),
                ("Left", .init(x: 0, y: 0.45, width: 1.0 / 3, height: 0.55)),
                ("Center", .init(x: 1.0 / 3, y: 0.45, width: 1.0 / 3, height: 0.55)),
                ("Right", .init(x: 2.0 / 3, y: 0.45, width: 1.0 / 3, height: 0.55)),
            ]
        case .stageManager:
            // Measured on the 1512×884 main display: the Stage Manager
            // strip occupies 234 pt on the left, the stage 1278 pt on the
            // right (234 / 1512 = 0.1548). The strip is macOS chrome, not
            // usable by apps, so it stays empty and the whole stage is one
            // zone.
            return [
                ("Stage", .init(x: 0.155, y: 0, width: 0.845, height: 1)),
            ]
        }
    }

    func makeZones() -> [Zone] {
        zones.enumerated().map { index, entry in
            Zone(name: L10n.t(entry.name), rect: entry.rect.clamped, colorHex: ZonePalette.hex(at: index))
        }
    }
}
