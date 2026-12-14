import AppKit
import CoreGraphics

/// A snapshot of one connected display. Frames are in Cocoa global
/// coordinates (bottom-left origin); zone rects are normalised against
/// `visibleFrame`.
struct DisplayInfo: Identifiable, Hashable {
    let displayID: CGDirectDisplayID
    let uuid: String
    let name: String
    let frame: CGRect
    let visibleFrame: CGRect
    let isPrimary: Bool
    let isBuiltIn: Bool

    var id: String { uuid }

    var aspect: CGFloat {
        guard visibleFrame.height > 0 else { return 16.0 / 10.0 }
        return visibleFrame.width / visibleFrame.height
    }

    var resolutionText: String {
        "\(Int(visibleFrame.width.rounded())) × \(Int(visibleFrame.height.rounded()))"
    }

    var subtitle: String {
        var parts = [resolutionText]
        if isPrimary { parts.append(L10n.t("Primary")) }
        return parts.joined(separator: " · ")
    }

    /// `NSScreen.localizedName` follows the OS language, not the app's.
    /// Replace the built-in panel's descriptive name so it matches the
    /// interface; external displays keep the name reported by their EDID.
    var displayName: String {
        guard isBuiltIn else { return name }
        let retina = name.localizedCaseInsensitiveContains("retina") || name.contains("视网膜")
        return L10n.t(retina ? "Built-in Retina Display" : "Built-in Display")
    }
}

enum DisplayRegistry {
    /// Snapshot the current screens, primary first, then left to right.
    @MainActor
    static func current() -> [DisplayInfo] {
        let screens = NSScreen.screens
        let mainID = CGMainDisplayID()
        let infos: [DisplayInfo] = screens.compactMap { screen in
            guard let displayID = screen.sparrowDisplayID else { return nil }
            return DisplayInfo(
                displayID: displayID,
                uuid: screen.sparrowUUID,
                name: screen.localizedName,
                frame: screen.frame,
                visibleFrame: screen.visibleFrame,
                isPrimary: displayID == mainID,
                isBuiltIn: CGDisplayIsBuiltin(displayID) != 0
            )
        }
        return ordered(infos)
    }

    /// Primary first, then remaining displays left to right, top to bottom.
    static func ordered(_ displays: [DisplayInfo]) -> [DisplayInfo] {
        displays.sorted { lhs, rhs in
            if lhs.isPrimary != rhs.isPrimary { return lhs.isPrimary }
            if abs(lhs.frame.minX - rhs.frame.minX) > 1 { return lhs.frame.minX < rhs.frame.minX }
            if abs(lhs.frame.minY - rhs.frame.minY) > 1 { return lhs.frame.minY > rhs.frame.minY }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    static func containing(_ rect: CGRect, in displays: [DisplayInfo]) -> DisplayInfo? {
        guard !displays.isEmpty else { return nil }
        var best: (display: DisplayInfo, area: CGFloat)?
        for display in displays {
            let intersection = rect.intersection(display.visibleFrame)
            guard !intersection.isNull, !intersection.isEmpty else { continue }
            let area = intersection.width * intersection.height
            if area > (best?.area ?? 0) {
                best = (display, area)
            }
        }
        return best?.display ?? displays.first
    }

    static func underPointer(_ displays: [DisplayInfo]) -> DisplayInfo? {
        let location = NSEvent.mouseLocation
        return displays.first(where: { $0.visibleFrame.contains(location) })
    }
}

extension NSScreen {
    var sparrowDisplayID: CGDirectDisplayID? {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
        return CGDirectDisplayID(number.uint32Value)
    }

    /// CoreGraphics' UUID survives reconnects and resolution changes, unlike
    /// the display's index.
    var sparrowUUID: String {
        guard let displayID = sparrowDisplayID else {
            return "unknown-\(localizedName)"
        }
        if let unmanaged = CGDisplayCreateUUIDFromDisplayID(displayID) {
            let uuid = unmanaged.takeRetainedValue()
            return (CFUUIDCreateString(nil, uuid) as String).lowercased()
        }
        return "fallback-\(localizedName)-\(Int(frame.width))x\(Int(frame.height))"
    }
}

/// Cocoa's bottom-left global coordinates and the Accessibility API's
/// top-left global coordinates are mirror images across the primary
/// display's height.
enum ScreenCoordinates {
    static var primaryHeight: CGFloat {
        NSScreen.screens.first?.frame.maxY ?? 0
    }

    static func toAX(_ rect: CGRect) -> CGRect {
        CGRect(
            x: rect.minX,
            y: primaryHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    static func toCocoa(_ rect: CGRect) -> CGRect {
        toAX(rect)
    }

    static func toAX(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: primaryHeight - point.y)
    }
}
