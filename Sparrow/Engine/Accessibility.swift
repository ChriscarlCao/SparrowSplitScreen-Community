import AppKit
import ApplicationServices

enum AXPermission {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    @discardableResult
    static func requestPrompt() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func openSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }
}

/// The window Sparrow is about to move, captured before any UI of ours takes
/// focus.
struct WindowTarget {
    let element: AXUIElement
    let pid: pid_t
    let frame: CGRect
}

enum FocusedWindow {
    /// The focused window of `pid`, or of the system-wide focused app when
    /// pid is nil.
    static func capture(pid: pid_t? = nil) -> WindowTarget? {
        let window: AXUIElement?
        let resolvedPID: pid_t

        if let pid {
            resolvedPID = pid
            let app = AXUIElementCreateApplication(pid)
            window = copyElement(app, kAXFocusedWindowAttribute)
                ?? (copyArray(app, kAXWindowsAttribute)?.first)
        } else {
            let system = AXUIElementCreateSystemWide()
            guard let app = copyElement(system, kAXFocusedApplicationAttribute) else { return nil }
            var pidValue: pid_t = 0
            AXUIElementGetPid(app, &pidValue)
            resolvedPID = pidValue
            window = copyElement(app, kAXFocusedWindowAttribute)
                ?? (copyArray(app, kAXWindowsAttribute)?.first)
        }

        guard let window, let frame = AXWindow.cocoaFrame(of: window) else { return nil }
        return WindowTarget(element: window, pid: resolvedPID, frame: frame)
    }

    private static func copyElement(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func copyArray(_ element: AXUIElement, _ attribute: String) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == CFArrayGetTypeID() else { return nil }
        return value as? [AXUIElement]
    }
}

enum AXWindow {
    /// The window's frame in Cocoa global coordinates.
    static func cocoaFrame(of element: AXUIElement) -> CGRect? {
        guard let origin: CGPoint = read(element, kAXPositionAttribute, type: .cgPoint),
              let size: CGSize = read(element, kAXSizeAttribute, type: .cgSize) else { return nil }
        let axRect = CGRect(origin: origin, size: size)
        guard !axRect.isNull, axRect.width > 0, axRect.height > 0 else { return nil }
        return ScreenCoordinates.toCocoa(axRect)
    }

    /// Writes a frame given in Cocoa global coordinates. Position is written
    /// first: resizing at the old origin makes the window reflow where the
    /// eye is still looking, which reads as a flicker. Move-only animation
    /// also skips size writes entirely, so a pure move costs one AX write per
    /// frame instead of two.
    @discardableResult
    static func setFrame(_ cocoaRect: CGRect, of element: AXUIElement, moveOnly: Bool = false) -> Bool {
        let axRect = ScreenCoordinates.toAX(cocoaRect)
        var origin = axRect.origin
        var size = axRect.size

        let positionValue = AXValueCreate(.cgPoint, &origin)
        let sizeValue = AXValueCreate(.cgSize, &size)

        var positionOK = false
        if let positionValue {
            positionOK = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, positionValue) == .success
        }
        var sizeOK = false
        if !moveOnly, let sizeValue {
            sizeOK = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue) == .success
        }
        return positionOK || sizeOK
    }

    static func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        let result = AXUIElementIsAttributeSettable(element, attribute as CFString, &settable)
        return result == .success && settable.boolValue
    }

    private static func read<T>(_ element: AXUIElement, _ attribute: String, type: AXValueType) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        let axValue = value as! AXValue
        switch type {
        case .cgPoint:
            var point = CGPoint.zero
            guard AXValueGetValue(axValue, .cgPoint, &point) else { return nil }
            return point as? T
        case .cgSize:
            var size = CGSize.zero
            guard AXValueGetValue(axValue, .cgSize, &size) else { return nil }
            return size as? T
        case .cgRect:
            var rect = CGRect.zero
            guard AXValueGetValue(axValue, .cgRect, &rect) else { return nil }
            return rect as? T
        default:
            return nil
        }
    }
}
