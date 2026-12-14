import AppKit
import SwiftUI

/// The numbered zone overlay: one borderless panel per display, drawn over
/// the visible frame. Click a zone (or type its number) to place the window
/// that was focused when the overlay appeared.
@MainActor
final class ZoneOverlayController {
    static let shared = ZoneOverlayController()

    private var panels: [OverlayPanel] = []
    private var panelDisplays: [CGWindowID: DisplayInfo] = [:]
    private var capturedTarget: WindowTarget?
    private var localMouseMonitor: Any?
    private var globalMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var globalKeyMonitor: Any?
    private var activationObserver: NSObjectProtocol?
    private var screenObserver: NSObjectProtocol?
    private var autoHideTask: Task<Void, Never>?

    private(set) var isVisible = false

    func toggle() {
        if isVisible { hide() } else { show(only: nil) }
    }

    func show(only display: DisplayInfo? = nil) {
        hide(immediately: true)
        let state = AppState.shared
        let displays = display.map { [$0] } ?? state.displays
        guard !displays.isEmpty else { return }

        capturedTarget = state.captureTarget()
        let hasTarget = capturedTarget != nil
        isVisible = true

        for display in displays {
            let panel = OverlayPanel(
                contentRect: display.visibleFrame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.animationBehavior = .none
            panel.isReleasedWhenClosed = false
            panel.becomesKeyOnlyIfNeeded = true
            panel.acceptsMouseMovedEvents = true

            let view = ZoneOverlayView(
                display: display,
                layout: state.layout(for: display),
                hasTarget: hasTarget,
                onSelect: { [weak self] zone in
                    self?.select(zone, on: display)
                }
            )
            .environment(\.locale, state.locale)
            panel.contentView = NSHostingView(rootView: view)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            panels.append(panel)
            panelDisplays[CGWindowID(panel.windowNumber)] = display
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            for panel in panels { panel.animator().alphaValue = 1 }
        }

        installMonitors()
        scheduleAutoHide()
    }

    func hide(immediately: Bool = false) {
        guard isVisible || !panels.isEmpty else { return }
        isVisible = false
        autoHideTask?.cancel()
        autoHideTask = nil
        removeMonitors()

        let closing = panels
        panels = []
        panelDisplays = [:]
        capturedTarget = nil

        if immediately {
            for panel in closing { panel.orderOut(nil) }
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.12
            for panel in closing { panel.animator().alphaValue = 0 }
        }, completionHandler: {
            for panel in closing { panel.orderOut(nil) }
        })
    }

    // MARK: - Selection

    private func select(_ zone: Zone, on display: DisplayInfo) {
        let target = capturedTarget
        hide(immediately: true)
        AppState.shared.apply(zone: zone, on: display, target: target)
    }

    private func selectSlot(_ slot: Int, on display: DisplayInfo) {
        guard let zone = AppState.shared.layout(for: display).zone(at: slot) else { return }
        select(zone, on: display)
    }

    private func displayForKeyboard() -> DisplayInfo? {
        if let display = DisplayRegistry.underPointer(AppState.shared.displays) {
            return display
        }
        if panelDisplays.count == 1 {
            return panelDisplays.values.first
        }
        return panelDisplays.values.first
    }

    // MARK: - Monitors

    private func installMonitors() {
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            if let window = event.window, self.panelDisplays[CGWindowID(window.windowNumber)] != nil {
                return event
            }
            self.hide()
            return event
        }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            DispatchQueue.main.async { self?.hide() }
        }

        let keyHandler: (NSEvent) -> Void = { [weak self] event in
            guard let self, self.isVisible else { return }
            if event.keyCode == 53 {
                self.hide()
                return
            }
            let modifiers = event.modifierFlags.intersection([.command, .control, .option])
            guard modifiers.isEmpty else { return }
            if let characters = event.charactersIgnoringModifiers,
               let number = Int(characters),
               number >= 1, number <= 9,
               let display = self.displayForKeyboard() {
                self.selectSlot(number, on: display)
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            keyHandler(event)
            return event
        }

        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { event in
            DispatchQueue.main.async { keyHandler(event) }
        }

        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async { self?.hide() }
        }

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async { self?.hide(immediately: true) }
        }
    }

    private func removeMonitors() {
        for monitor in [localMouseMonitor, globalMouseMonitor, localKeyMonitor, globalKeyMonitor] {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
        localMouseMonitor = nil
        globalMouseMonitor = nil
        localKeyMonitor = nil
        globalKeyMonitor = nil
        if let activationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(activationObserver)
            self.activationObserver = nil
        }
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
    }

    private func scheduleAutoHide() {
        autoHideTask?.cancel()
        autoHideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }
}

final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Overlay content

private struct ZoneOverlayView: View {
    let display: DisplayInfo
    let layout: ScreenLayout
    let hasTarget: Bool
    let onSelect: (Zone) -> Void

    @State private var hoveredID: UUID?

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .top) {
                Color.black.opacity(0.18)
                if layout.zones.isEmpty {
                    emptyState
                        .position(x: size.width / 2, y: size.height / 2)
                }
                ForEach(Array(layout.zones.enumerated()), id: \.element.id) { index, zone in
                    let rect = localRect(for: zone, in: size)
                    ZoneOverlayCard(
                        number: index + 1,
                        zone: zone,
                        isHovered: hoveredID == zone.id,
                        hasTarget: hasTarget
                    )
                    .frame(width: max(rect.width - 2, 1), height: max(rect.height - 2, 1))
                    .position(x: rect.midX, y: rect.midY)
                    .onHover { hovering in
                        if hovering {
                            hoveredID = zone.id
                        } else if hoveredID == zone.id {
                            hoveredID = nil
                        }
                    }
                    .onTapGesture { onSelect(zone) }
                }
                header
                    .padding(.top, 12)
            }
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "rectangle.split.2x1")
                .font(.system(size: 11, weight: .semibold))
            Text(display.displayName)
                .font(.system(size: 12, weight: .semibold))
            Text("·").foregroundStyle(.white.opacity(0.4))
            Text(LocalizedStringKey(hasTarget ? "Click a zone to place the window · esc to close" : "No focused window · esc to close"))
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.72))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Capsule().fill(Color.black.opacity(0.55)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
        .frame(maxWidth: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "rectangle.dashed")
                .font(.system(size: 28, weight: .light))
            Text("No zones on this display")
                .font(.system(size: 15, weight: .semibold))
            Text("Open the zone editor to add some.")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.7))
        }
        .foregroundStyle(.white)
        .padding(28)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
    }

    private func localRect(for zone: Zone, in size: CGSize) -> CGRect {
        CGRect(
            x: zone.rect.x * size.width,
            y: zone.rect.y * size.height,
            width: zone.rect.width * size.width,
            height: zone.rect.height * size.height
        )
    }
}

private struct ZoneOverlayCard: View {
    let number: Int
    let zone: Zone
    let isHovered: Bool
    let hasTarget: Bool

    private var color: Color { Color(hex: zone.colorHex) }

    var body: some View {
        GeometryReader { geometry in
            let showText = geometry.size.width > 78 && geometry.size.height > 44
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(color.opacity(isHovered ? 0.42 : 0.26))
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isHovered ? color.opacity(1) : Color.white.opacity(0.34),
                        lineWidth: isHovered ? 2.5 : 1.2
                    )
                if showText {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 7) {
                            Text("\(number)")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.8))
                                .frame(width: 20, height: 20)
                                .background(Circle().fill(.white.opacity(isHovered ? 1 : 0.86)))
                            Text(zone.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .shadow(color: .black.opacity(0.45), radius: 3, y: 1)
                        }
                        Text(zone.rect.summary)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.66))
                            .shadow(color: .black.opacity(0.4), radius: 2, y: 1)
                    }
                    .padding(12)
                }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .scaleEffect(isHovered ? 1.006 : 1)
        .shadow(color: color.opacity(isHovered ? 0.55 : 0), radius: isHovered ? 18 : 0)
        .animation(.easeOut(duration: 0.14), value: isHovered)
        .opacity(hasTarget ? 1 : 0.82)
        .help(hasTarget ? "Move the focused window to \(zone.name)" : "No focused window to move")
    }
}

// MARK: - Target flash

/// Briefly outlines the zone a window is flying to. Non-interactive, above
/// normal windows, gone before it gets in the way.
@MainActor
final class ZoneFlashController {
    static let shared = ZoneFlashController()

    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?

    func flash(rect: CGRect, colorHex: String, title: String) {
        hideTask?.cancel()
        panel?.orderOut(nil)

        let panel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(
            rootView: ZoneFlashView(color: Color(hex: colorHex), title: title, showTitle: rect.width > 130)
        )
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        self.panel = panel

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.08
            panel.animator().alphaValue = 1
        }

        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 620_000_000)
            guard !Task.isCancelled else { return }
            await NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                panel.animator().alphaValue = 0
            }
            try? await Task.sleep(nanoseconds: 240_000_000)
            panel.orderOut(nil)
            if self?.panel === panel { self?.panel = nil }
        }
    }
}

private struct ZoneFlashView: View {
    let color: Color
    let title: String
    let showTitle: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            if showTitle {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(color.opacity(0.92)))
                    .padding(8)
                    .shadow(color: color.opacity(0.25), radius: 6, y: 2)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .padding(8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}