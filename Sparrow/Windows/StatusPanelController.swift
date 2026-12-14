import AppKit
import SwiftUI

/// The glass panel under the menu bar item. A non-activating panel, so
/// opening it never steals focus from the app the user is working in.
@MainActor
final class StatusPanelController {
    private var panel: NSPanel?
    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var keyMonitor: Any?
    private(set) var isVisible = false

    weak var statusItemWindow: NSWindow?

    private let panelWidth = Chrome.menuBarPanelSize.width
    private let maximumHeight = Chrome.menuBarPanelSize.height + 80
    /// A one-zone panel is 488pt tall; the first show opens at the compact
    /// size instead of flashing the old 640pt sheet before it measures.
    private var preferredHeight: CGFloat = 488
    /// SwiftUI's fixed-size measurement lands one outer padding short for
    /// this root; reserve the footer inset so the glass pills never clip.
    private let contentSafetyInset: CGFloat = 20
    private var hostingView: NSHostingView<AnyView>?

    func toggle(relativeTo button: NSStatusBarButton) {
        if isVisible {
            hide()
        } else {
            show(relativeTo: button)
        }
    }

    func show(relativeTo button: NSStatusBarButton) {
        guard let buttonWindow = button.window else { return }
        let panel = ensurePanel()

        // Anchor to the display the pointer is on. The status item's window
        // can report coordinates in another display's space when "Displays
        // have separate Spaces" is on, which used to strand the panel below
        // the built-in screen. At click time the pointer is on the menu bar
        // item, so the pointer's screen is the correct anchor.
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) })
            ?? buttonWindow.screen
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let screen else { return }
        let visible = screen.visibleFrame

        // Let SwiftUI report the compact content height; the panel follows
        // it instead of leaving a tall empty sheet under a short zone list.
        hostingView?.layoutSubtreeIfNeeded()
        if let fitting = hostingView?.fittingSize.height, fitting > 0 {
            preferredHeight = clampedHeight(fitting)
        }

        var originX = pointer.x - panelWidth / 2
        originX = min(max(originX, visible.minX + 10), visible.maxX - panelWidth - 10)
        var originY = visible.maxY - preferredHeight - 6
        originY = max(originY, visible.minY + 10)

        panel.setFrame(
            CGRect(origin: CGPoint(x: originX, y: originY), size: CGSize(width: panelWidth, height: preferredHeight)),
            display: true
        )

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        isVisible = true
        installMonitors()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        removeMonitors()
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.10
            panel.animator().alphaValue = 0
        }, completionHandler: {
            panel.orderOut(nil)
        })
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let panel = StatusPanel(
            contentRect: NSRect(origin: .zero, size: CGSize(width: panelWidth, height: preferredHeight)),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.acceptsMouseMovedEvents = true

        let root = AnyView(
            MenuBarView { [weak self] height in
                Task { @MainActor in
                    self?.updatePreferredHeight(height)
                }
            }
            .environmentObject(AppState.shared)
        )
        let hosting = NSHostingView(rootView: root)
        // NSHostingView otherwise resizes the panel back to its own fitting
        // size, fighting the measured compact height and clipping the footer.
        hosting.sizingOptions = []
        hosting.frame = NSRect(origin: .zero, size: CGSize(width: panelWidth, height: preferredHeight))
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
        self.hostingView = hosting
        self.panel = panel
        return panel
    }

    private func clampedHeight(_ raw: CGFloat) -> CGFloat {
        let screenLimit = (NSScreen.main?.visibleFrame.height ?? 900) - 24
        return min(max(raw.rounded() + contentSafetyInset, 360), min(maximumHeight, screenLimit))
    }

    private func updatePreferredHeight(_ raw: CGFloat) {
        let height = clampedHeight(raw)
        guard abs(height - preferredHeight) > 0.5 else { return }
        preferredHeight = height
        guard isVisible, let panel else { return }
        var frame = panel.frame
        let top = frame.maxY
        frame.size.height = height
        frame.origin.y = top - height
        panel.setFrame(frame, display: true)
    }

    private func installMonitors() {
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 {
                    self.hide()
                    return nil
                }
                return event
            }
            if let window = event.window,
               window === self.panel || window === self.statusItemWindow {
                return event
            }
            self.hide()
            return event
        }

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            DispatchQueue.main.async { self?.hide() }
        }

        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard event.keyCode == 53 else { return }
            DispatchQueue.main.async { self?.hide() }
        }
    }

    private func removeMonitors() {
        for monitor in [localMonitor, globalMonitor, keyMonitor] {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
        localMonitor = nil
        globalMonitor = nil
        keyMonitor = nil
    }
}

final class StatusPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}