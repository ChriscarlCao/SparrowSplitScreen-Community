import AppKit
import ApplicationServices

/// Turns zones into window moves: target resolution, the gap, cross-display
/// cycling, sending a window to the next display, and undo.
@MainActor
final class ZoneEngine {
    private unowned let state: AppState
    private var undoEntry: (window: AXUIElement, frame: CGRect, zoneName: String)?

    init(state: AppState) {
        self.state = state
    }

    // MARK: - Public actions

    func applySlot(_ slot: Int) {
        let target = captureWindow()
        guard let display = activeDisplay(target: target) else {
            announce(L10n.t("No display available"))
            return
        }
        guard let zone = state.layouts[display.uuid]?.zone(at: slot) else {
            announce(L10n.format("No zone %d on %@", slot, display.displayName))
            return
        }
        apply(zone: zone, on: display, target: target)
    }

    func cycle(forward: Bool) {
        guard let target = captureWindow() else {
            announceNoTarget()
            return
        }
        let ordered = DisplayRegistry.ordered(state.displays)
        guard !ordered.isEmpty else { return }

        var entries: [(display: DisplayInfo, zone: Zone)] = []
        for display in ordered {
            for zone in state.layouts[display.uuid]?.zones ?? [] {
                entries.append((display, zone))
            }
        }
        guard !entries.isEmpty else {
            announce(L10n.t("No zones on any display"))
            return
        }

        let currentDisplay = DisplayRegistry.containing(target.frame, in: ordered) ?? ordered[0]
        let currentZones = state.layouts[currentDisplay.uuid]?.zones ?? []
        let currentIndex = bestZoneIndex(for: target.frame, in: currentZones, display: currentDisplay)

        let globalIndex: Int
        if let currentIndex,
           let index = entries.firstIndex(where: {
               $0.display.uuid == currentDisplay.uuid && $0.zone.id == currentZones[currentIndex].id
           }) {
            globalIndex = index
        } else {
            let firstOnDisplay = entries.firstIndex(where: { $0.display.uuid == currentDisplay.uuid }) ?? 0
            let lastOnDisplay = entries.lastIndex(where: { $0.display.uuid == currentDisplay.uuid }) ?? (entries.count - 1)
            globalIndex = forward ? firstOnDisplay - 1 : lastOnDisplay + 1
        }

        let count = entries.count
        let nextIndex = ((globalIndex + (forward ? 1 : -1)) % count + count) % count
        let entry = entries[nextIndex]
        apply(zone: entry.zone, on: entry.display, target: target)
    }

    func sendToNextDisplay() {
        guard let target = captureWindow() else {
            announceNoTarget()
            return
        }
        let ordered = DisplayRegistry.ordered(state.displays)
        guard ordered.count > 1 else {
            announce(L10n.t("Only one display is connected"))
            return
        }
        let current = DisplayRegistry.containing(target.frame, in: ordered) ?? ordered[0]
        guard let index = ordered.firstIndex(where: { $0.uuid == current.uuid }) else { return }
        let next = ordered[(index + 1) % ordered.count]

        let relative = NormalizedRect.from(target.frame, in: current.visibleFrame).clamped
        var rect = relative.rect(in: next.visibleFrame)
        rect = clamp(rect, to: next.visibleFrame)

        undoEntry = (target.element, target.frame, L10n.t("display move"))
        let flash = state.settings.flashTarget
        WindowAnimator.shared.move(
            target.element,
            to: rect,
            animated: state.settings.animateMoves
        ) {
            if flash {
                ZoneFlashController.shared.flash(
                    rect: rect,
                    colorHex: ZonePalette.hex(at: 0),
                    title: next.name
                )
            }
        }
        announce(L10n.format("Sent to %@", next.name))
    }

    func undo() {
        guard let entry = undoEntry else {
            announce(L10n.t("Nothing to undo"))
            return
        }
        guard AXPermission.isTrusted else {
            requestPermission()
            return
        }
        undoEntry = nil
        WindowAnimator.shared.move(
            entry.window,
            to: entry.frame,
            animated: state.settings.animateMoves
        )
        announce(L10n.format("Undid %@", entry.zoneName))
    }

    // MARK: - Core

    func apply(zone: Zone, on display: DisplayInfo, target: WindowTarget? = nil) {
        guard AXPermission.isTrusted else {
            requestPermission()
            return
        }
        guard let target = target ?? captureWindow() else {
            announceNoTarget()
            return
        }
        let rect = targetRect(for: zone, on: display)
        undoEntry = (target.element, target.frame, zone.name)
        let flash = state.settings.flashTarget
        WindowAnimator.shared.move(
            target.element,
            to: rect,
            animated: state.settings.animateMoves
        ) {
            if flash {
                ZoneFlashController.shared.flash(
                    rect: rect,
                    colorHex: zone.colorHex,
                    title: zone.name
                )
            }
        }
        announce("\(zone.name) · \(display.displayName)")
    }

    func targetRect(for zone: Zone, on display: DisplayInfo) -> CGRect {
        let base = zone.rect.rect(in: display.visibleFrame)
        let gap = CGFloat(max(0, state.settings.gap))
        guard gap > 0 else { return rounded(base) }
        let inset = base.insetBy(dx: gap, dy: gap)
        guard inset.width >= 80, inset.height >= 60 else { return rounded(base) }
        return rounded(inset)
    }

    func captureWindow() -> WindowTarget? {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        if NSApp.isActive, let app = state.lastExternalApp, app.processIdentifier != ownPID {
            if let target = FocusedWindow.capture(pid: app.processIdentifier) {
                return target
            }
        }
        if let target = FocusedWindow.capture(), target.pid != ownPID {
            return target
        }
        if let app = state.lastExternalApp, app.processIdentifier != ownPID {
            return FocusedWindow.capture(pid: app.processIdentifier)
        }
        return nil
    }

    func activeDisplay(target: WindowTarget?) -> DisplayInfo? {
        let displays = state.displays
        guard !displays.isEmpty else { return nil }
        switch state.settings.zoneTarget {
        case .mainDisplay:
            return displays.first(where: { $0.isPrimary }) ?? displays.first
        case .pointer:
            return DisplayRegistry.underPointer(displays)
                ?? target.flatMap { DisplayRegistry.containing($0.frame, in: displays) }
                ?? displays.first
        case .focusedWindow:
            if let target, let display = DisplayRegistry.containing(target.frame, in: displays) {
                return display
            }
            if let display = DisplayRegistry.underPointer(displays) {
                return display
            }
            return displays.first
        }
    }

    // MARK: - Helpers

    private func bestZoneIndex(for windowFrame: CGRect, in zones: [Zone], display: DisplayInfo) -> Int? {
        var best: (index: Int, area: CGFloat)?
        for (index, zone) in zones.enumerated() {
            let zoneRect = zone.rect.rect(in: display.visibleFrame)
            let intersection = zoneRect.intersection(windowFrame)
            guard !intersection.isNull, !intersection.isEmpty else { continue }
            let area = intersection.width * intersection.height
            if area > (best?.area ?? 0) {
                best = (index, area)
            }
        }
        return best?.index
    }

    private func clamp(_ rect: CGRect, to frame: CGRect) -> CGRect {
        var width = min(rect.width, frame.width)
        var height = min(rect.height, frame.height)
        width = max(width, min(120, frame.width))
        height = max(height, min(80, frame.height))
        let x = min(max(rect.minX, frame.minX), frame.maxX - width)
        let y = min(max(rect.minY, frame.minY), frame.maxY - height)
        return rounded(CGRect(x: x, y: y, width: width, height: height))
    }

    private func rounded(_ rect: CGRect) -> CGRect {
        CGRect(
            x: rect.minX.rounded(),
            y: rect.minY.rounded(),
            width: max(1, rect.width.rounded()),
            height: max(1, rect.height.rounded())
        )
    }

    private func requestPermission() {
        announce(L10n.t("Grant Accessibility access to move windows"))
        AXPermission.requestPrompt()
        state.refreshTrust()
        NSSound.beep()
    }

    private func announceNoTarget() {
        announce(L10n.t("No focused window to move"))
        NSSound.beep()
    }

    private func announce(_ message: String) {
        state.setStatus(message)
    }
}