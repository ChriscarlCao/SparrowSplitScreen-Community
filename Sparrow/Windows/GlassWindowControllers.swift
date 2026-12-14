import AppKit
import SwiftUI

/// A titled window with a transparent title bar, so the glass surface runs
/// edge to edge while the standard traffic lights stay native.
@MainActor
class GlassWindowController: NSWindowController, NSWindowDelegate {
    private var themeObserver: NSObjectProtocol?
    private var languageObserver: NSObjectProtocol?
    private let titleKey: String
    var onWindowClose: (() -> Void)?

    init(
        title: String,
        size: CGSize,
        minSize: CGSize,
        resizable: Bool = true,
        miniaturizable: Bool = true,
        autosaveName: String? = nil,
        hostingView: NSView
    ) {
        titleKey = title
        var mask: NSWindow.StyleMask = [.borderless, .closable]
        if resizable { mask.insert(.resizable) }
        if miniaturizable { mask.insert(.miniaturizable) }

        let window = SparrowWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: mask,
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t(title)
        window.isMovableByWindowBackground = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        window.isReleasedWhenClosed = false
        window.minSize = minSize
        window.contentMinSize = minSize

        let surface = WindowSurfaceView(frame: NSRect(origin: .zero, size: size))
        hostingView.frame = surface.bounds
        hostingView.autoresizingMask = [.width, .height]
        surface.addSubview(hostingView)

        let trafficLights = WindowTrafficLightsView()
        trafficLights.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(trafficLights)
        NSLayoutConstraint.activate([
            trafficLights.leadingAnchor.constraint(equalTo: surface.leadingAnchor, constant: 12),
            trafficLights.topAnchor.constraint(equalTo: surface.topAnchor, constant: 12),
            trafficLights.widthAnchor.constraint(equalToConstant: 60),
            trafficLights.heightAnchor.constraint(equalToConstant: 20)
        ])

        // A borderless window has no AppKit resize edges. This overlay only
        // claims the outer 7pt, so the whole interior still reaches SwiftUI.
        let resize = WindowResizeOverlay(frame: surface.bounds)
        resize.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(resize)
        NSLayoutConstraint.activate([
            resize.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            resize.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            resize.topAnchor.constraint(equalTo: surface.topAnchor),
            resize.bottomAnchor.constraint(equalTo: surface.bottomAnchor)
        ])
        surface.addSubview(trafficLights, positioned: .above, relativeTo: resize)
        window.contentView = surface
        Self.center(window, on: Self.pointerScreen())
        if let autosaveName {
            window.setFrameAutosaveName(autosaveName)
        }
        window.tabbingMode = .disallowed

        super.init(window: window)
        window.delegate = self
        applyAppearance()

        themeObserver = NotificationCenter.default.addObserver(
            forName: ThemeManager.didChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async { self?.applyAppearance() }
        }

        languageObserver = NotificationCenter.default.addObserver(
            forName: .sparrowLanguageDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.window?.title = L10n.t(self.titleKey)
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let themeObserver {
            NotificationCenter.default.removeObserver(themeObserver)
        }
        if let languageObserver {
            NotificationCenter.default.removeObserver(languageObserver)
        }
    }

    func applyAppearance() {
        switch ThemeManager.current.scheme {
        case .dark: window?.appearance = NSAppearance(named: .darkAqua)
        case .light: window?.appearance = NSAppearance(named: .aqua)
        default: window?.appearance = nil
        }
    }

    func present() {
        guard let window else { return }
        // A remembered frame can belong to a display that is no longer
        // connected — or be smaller than the current minimum after a layout
        // change. Never strand or shrink a window below its content.
        let minimum = window.minSize
        var frame = window.frame
        if frame.width < minimum.width || frame.height < minimum.height {
            frame.size.width = max(frame.width, minimum.width)
            frame.size.height = max(frame.height, minimum.height)
            window.setFrame(frame, display: false)
        }
        if !NSScreen.screens.contains(where: { $0.visibleFrame.contains(window.frame) }) {
            Self.center(window, on: Self.pointerScreen())
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        applyAppearance()
    }

    /// The display the user is actually looking at, falling back to the main
    /// display when the pointer sits in a gap between screens.
    static func pointerScreen() -> NSScreen? {
        let location = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { $0.frame.contains(location) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    private static func center(_ window: NSWindow, on screen: NSScreen?) {
        guard let visible = screen?.visibleFrame else {
            window.center()
            return
        }
        let size = window.frame.size
        window.setFrameOrigin(NSPoint(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.midY - size.height / 2).rounded()
        ))
    }

    func windowWillClose(_ notification: Notification) {
        onWindowClose?()
    }
}


// MARK: - Borderless window chrome

/// A borderless window still needs to become key for text fields and keyboard
/// shortcuts. Keeping the title bar out of AppKit lets the whole surface use
/// the 26pt Hourscape corner instead of the system's smaller window radius.
final class SparrowWindow: NSWindow {
    /// Editor-local ⌘N: borderless windows do not reliably route SwiftUI key
    /// equivalents, so the window forwards the one command the editor needs.
    var onCommandN: (() -> Void)?

    private var preZoomFrame: NSRect?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        // Borderless windows are not always in the standard window-menu
        // responder path, so keep the two expected shortcuts explicit.
        if event.type == .keyDown,
           attachedSheet == nil,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command),
           let key = event.charactersIgnoringModifiers {
            if key == "w" {
                performClose(nil)
                return
            }
            if key == "m" {
                performMiniaturize(nil)
                return
            }
            if key == "n", let onCommandN {
                onCommandN()
                return
            }
        }
        super.sendEvent(event)
    }

    override func performClose(_ sender: Any?) {
        close()
    }

    override func performZoom(_ sender: Any?) {
        toggleZoom()
    }

    func toggleZoom() {
        if let preZoomFrame {
            setFrame(preZoomFrame, display: true, animate: true)
            self.preZoomFrame = nil
        } else {
            preZoomFrame = frame
            let target = screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? frame
            setFrame(target, display: true, animate: true)
        }
    }
}

/// The one clipped glass surface of a borderless window. The hosting view and
/// the traffic lights both live inside it, so SwiftUI content and AppKit chrome
/// share exactly the same corner curve.
final class WindowSurfaceView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = Chrome.windowCornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("WindowSurfaceView does not load from a nib")
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        layer?.backgroundColor = NSColor.clear.cgColor
    }
}

/// The three standard controls, drawn by us because a borderless window has no
/// title bar for AppKit to put them in.
final class WindowTrafficLightsView: NSView {
    private let close = TrafficLightButton(kind: .close)
    private let minimize = TrafficLightButton(kind: .minimize)
    private let zoom = TrafficLightButton(kind: .zoom)
    private var observers: [NSObjectProtocol] = []

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        for (index, button) in [close, minimize, zoom].enumerated() {
            button.frame = NSRect(x: CGFloat(index) * 20, y: 0, width: 20, height: 20)
            addSubview(button)
        }
        close.action = #selector(closePressed)
        close.target = self
        minimize.action = #selector(minimizePressed)
        minimize.target = self
        zoom.action = #selector(zoomPressed)
        zoom.target = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("WindowTrafficLightsView does not load from a nib")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        guard let window else { return }
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification,
                     NSWindow.didBecomeMainNotification, NSWindow.didResignMainNotification] {
            observers.append(NotificationCenter.default.addObserver(
                forName: name, object: window, queue: .main
            ) { [weak self] _ in
                self?.subviews.forEach { $0.needsDisplay = true }
            })
        }
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    @objc private func closePressed() { window?.performClose(nil) }
    @objc private func minimizePressed() { window?.performMiniaturize(nil) }
    @objc private func zoomPressed() { window?.performZoom(nil) }
}

private final class TrafficLightButton: NSButton {
    enum Kind: CaseIterable { case close, minimize, zoom }
    let kind: Kind
    private var hovering = false
    private var tracking: NSTrackingArea?

    init(kind: Kind) {
        self.kind = kind
        super.init(frame: .zero)
        isBordered = false
        title = ""
        focusRingType = .none
        setButtonType(.momentaryChange)
        switch kind {
        case .close:
            toolTip = L10n.t("Close")
            setAccessibilityLabel(L10n.t("Close"))
        case .minimize:
            toolTip = L10n.t("Minimize")
            setAccessibilityLabel(L10n.t("Minimize"))
        case .zoom:
            toolTip = L10n.t("Zoom")
            setAccessibilityLabel(L10n.t("Zoom"))
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("TrafficLightButton does not load from a nib")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let active = window?.isKeyWindow == true
        let base: NSColor
        switch kind {
        case .close: base = NSColor(srgbRed: 1.00, green: 0.37, blue: 0.34, alpha: 1)
        case .minimize: base = NSColor(srgbRed: 1.00, green: 0.74, blue: 0.18, alpha: 1)
        case .zoom: base = NSColor(srgbRed: 0.16, green: 0.78, blue: 0.25, alpha: 1)
        }
        let color = active ? base : NSColor(white: 0.50, alpha: 1)
        let dot = bounds.insetBy(dx: 3.25, dy: 3.25)
        let path = NSBezierPath(ovalIn: dot)
        color.setFill()
        path.fill()
        NSColor.black.withAlphaComponent(0.18).setStroke()
        path.lineWidth = 0.6
        path.stroke()

        guard hovering, active else { return }
        NSColor.black.withAlphaComponent(0.72).setStroke()
        let glyph = NSBezierPath()
        glyph.lineWidth = 1.1
        switch kind {
        case .close:
            glyph.move(to: NSPoint(x: dot.midX - 2.4, y: dot.midY - 2.4))
            glyph.line(to: NSPoint(x: dot.midX + 2.4, y: dot.midY + 2.4))
            glyph.move(to: NSPoint(x: dot.midX - 2.4, y: dot.midY + 2.4))
            glyph.line(to: NSPoint(x: dot.midX + 2.4, y: dot.midY - 2.4))
        case .minimize:
            glyph.move(to: NSPoint(x: dot.midX - 2.8, y: dot.midY))
            glyph.line(to: NSPoint(x: dot.midX + 2.8, y: dot.midY))
        case .zoom:
            glyph.move(to: NSPoint(x: dot.midX - 2.5, y: dot.midY - 1.5))
            glyph.line(to: NSPoint(x: dot.midX - 2.5, y: dot.midY + 2.5))
            glyph.line(to: NSPoint(x: dot.midX + 1.5, y: dot.midY + 2.5))
            glyph.move(to: NSPoint(x: dot.midX + 2.5, y: dot.midY - 2.5))
            glyph.line(to: NSPoint(x: dot.midX + 2.5, y: dot.midY + 1.5))
            glyph.line(to: NSPoint(x: dot.midX - 1.5, y: dot.midY - 2.5))
        }
        glyph.stroke()
    }
}


/// Borderless windows lose AppKit's edge-resize tracking. The overlay sits on
/// top but returns nil from `hitTest` everywhere except a 7pt rim, so buttons,
/// canvas drags and text fields keep working while the edges resize.
final class WindowResizeOverlay: NSView {
    private struct Drag {
        let edges: Edge
        let mouse: NSPoint
        let frame: NSRect
    }

    private struct Edge: OptionSet {
        let rawValue: Int
        static let left = Edge(rawValue: 1 << 0)
        static let right = Edge(rawValue: 1 << 1)
        static let bottom = Edge(rawValue: 1 << 2)
        static let top = Edge(rawValue: 1 << 3)
    }

    private var drag: Drag?
    private let rim: CGFloat = 7
    private let corner: CGFloat = 16


    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard bounds.contains(local) else { return nil }
        let edges = edges(at: local)
        return edges.isEmpty ? nil : self
    }

    override func resetCursorRects() {
        let bounds = self.bounds
        let r = rim
        let c = corner
        addCursorRect(NSRect(x: 0, y: c, width: r, height: bounds.height - 2 * c), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: bounds.width - r, y: c, width: r, height: bounds.height - 2 * c), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: c, y: 0, width: bounds.width - 2 * c, height: r), cursor: .resizeUpDown)
        addCursorRect(NSRect(x: c, y: bounds.height - r, width: bounds.width - 2 * c, height: r), cursor: .resizeUpDown)
        addCursorRect(NSRect(x: 0, y: 0, width: c, height: c), cursor: .frameResize(position: .bottomLeft, directions: .all))
        addCursorRect(NSRect(x: bounds.width - c, y: 0, width: c, height: c), cursor: .frameResize(position: .bottomRight, directions: .all))
        addCursorRect(NSRect(x: 0, y: bounds.height - c, width: c, height: c), cursor: .frameResize(position: .topLeft, directions: .all))
        addCursorRect(NSRect(x: bounds.width - c, y: bounds.height - c, width: c, height: c), cursor: .frameResize(position: .topRight, directions: .all))
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        window.makeKey()
        drag = Drag(
            edges: edges(at: convert(event.locationInWindow, from: nil)),
            mouse: NSEvent.mouseLocation,
            frame: window.frame
        )
    }

    override func mouseDragged(with event: NSEvent) {
        guard let drag, let window else { return }
        let current = NSEvent.mouseLocation
        let dx = current.x - drag.mouse.x
        let dy = current.y - drag.mouse.y
        let start = drag.frame
        let minimum = window.minSize
        var frame = start

        if drag.edges.contains(.left) {
            let width = max(minimum.width, start.width - dx)
            frame.size.width = width
            frame.origin.x = start.maxX - width
        }
        if drag.edges.contains(.right) {
            frame.size.width = max(minimum.width, start.width + dx)
        }
        if drag.edges.contains(.bottom) {
            let height = max(minimum.height, start.height - dy)
            frame.size.height = height
            frame.origin.y = start.maxY - height
        }
        if drag.edges.contains(.top) {
            frame.size.height = max(minimum.height, start.height + dy)
        }
        window.setFrame(frame, display: true)
    }

    override func mouseUp(with event: NSEvent) {
        drag = nil
        window?.invalidateCursorRects(for: self)
    }

    private func edges(at point: NSPoint) -> Edge {
        var edges: Edge = []
        let nearLeft = point.x < rim || (point.x < corner && point.y < corner) || (point.x < corner && point.y > bounds.height - corner)
        let nearRight = point.x > bounds.width - rim || (point.x > bounds.width - corner && point.y < corner) || (point.x > bounds.width - corner && point.y > bounds.height - corner)
        let nearBottom = point.y < rim || (point.y < corner && point.x < corner) || (point.y < corner && point.x > bounds.width - corner)
        let nearTop = point.y > bounds.height - rim || (point.y > bounds.height - corner && point.x < corner) || (point.y > bounds.height - corner && point.x > bounds.width - corner)
        if nearLeft { edges.insert(.left) }
        if nearRight { edges.insert(.right) }
        if nearBottom { edges.insert(.bottom) }
        if nearTop { edges.insert(.top) }
        return edges
    }
}

/// A transparent AppKit strip placed under a SwiftUI top bar. Empty title-bar
/// area drags the window; SwiftUI controls layered above it still receive
/// their clicks normally.
struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowDragHandleView { WindowDragHandleView() }
    func updateNSView(_ nsView: WindowDragHandleView, context: Context) {}
}

final class WindowDragHandleView: NSView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        if event.clickCount == 2 {
            window.performZoom(nil)
        } else {
            window.performDrag(with: event)
        }
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }
}

@MainActor
final class EditorWindowController: GlassWindowController {
    init() {
        let root = AnyView(ZoneEditorView().environmentObject(AppState.shared))
        let hosting = NSHostingView(rootView: root)
        let visible = (Self.pointerScreen() ?? NSScreen.main)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(
            width: min(1240, max(1040, visible.width - 60)),
            height: min(820, max(660, visible.height - 60))
        )
        super.init(
            title: "Sparrow — Zone Editor",
            size: size,
            minSize: CGSize(width: 1040, height: 660),
            resizable: true,
            autosaveName: "Sparrow.Editor",
            hostingView: hosting
        )
        (window as? SparrowWindow)?.onCommandN = {
            NotificationCenter.default.post(name: .sparrowAddZone, object: nil)
        }
    }
}

@MainActor
final class SettingsWindowController: GlassWindowController {
    init() {
        let root = AnyView(SettingsView().environmentObject(AppState.shared))
        let hosting = NSHostingView(rootView: root)
        let visible = (Self.pointerScreen() ?? NSScreen.main)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(
            width: min(940, max(840, visible.width - 60)),
            height: min(640, max(560, visible.height - 60))
        )
        super.init(
            title: "Sparrow Settings",
            size: size,
            minSize: CGSize(width: 840, height: 560),
            resizable: true,
            autosaveName: "Sparrow.Settings",
            hostingView: hosting
        )
    }
}

@MainActor
final class WelcomeWindowController: GlassWindowController {
    init() {
        let root = AnyView(WelcomeView().environmentObject(AppState.shared))
        let hosting = NSHostingView(rootView: root)
        let visible = (Self.pointerScreen() ?? NSScreen.main)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(
            width: 600,
            height: min(580, max(540, visible.height - 80))
        )
        super.init(
            title: "Welcome to Sparrow",
            size: size,
            minSize: CGSize(width: 560, height: 540),
            resizable: true,
            miniaturizable: false,
            autosaveName: nil,
            hostingView: hosting
        )
        onWindowClose = {
            AppState.shared.markOnboarded()
        }
    }
}