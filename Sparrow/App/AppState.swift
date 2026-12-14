import AppKit
import Combine
import SwiftUI

extension Notification.Name {
    static let sparrowThemeDidChange = Notification.Name("Sparrow.themeDidChange")
    static let sparrowOpenEditor = Notification.Name("Sparrow.openEditor")
    static let sparrowOpenSettings = Notification.Name("Sparrow.openSettings")
    static let sparrowOpenWelcome = Notification.Name("Sparrow.openWelcome")
    static let sparrowLanguageDidChange = Notification.Name("Sparrow.languageDidChange")
}

/// The single source of truth for layouts, settings, displays and the
/// actions both the menu bar and the editor drive.
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published private(set) var layouts: [String: ScreenLayout]
    @Published private(set) var displays: [DisplayInfo] = []
    @Published var selectedDisplayUUID: String?
    @Published private(set) var settings: AppSettings
    @Published private(set) var axTrusted: Bool = AXPermission.isTrusted
    @Published var statusMessage: String?
    @Published private(set) var lastExternalApp: NSRunningApplication?
    @Published private(set) var launchAtLoginNote: String?

    let store: LayoutStore
    private lazy var engine = ZoneEngine(state: self)
    private var statusClearTask: Task<Void, Never>?

    private init() {
        store = LayoutStore()
        layouts = store.layouts
        settings = store.settings
        L10n.language = settings.language
        ThemeManager.current = settings.theme
        refreshDisplays()
        axTrusted = AXPermission.isTrusted
    }

    // MARK: - Displays and layouts

    var selectedDisplay: DisplayInfo? {
        displays.first(where: { $0.uuid == selectedDisplayUUID }) ?? displays.first
    }

    var primaryDisplay: DisplayInfo? {
        displays.first(where: { $0.isPrimary }) ?? displays.first
    }

    /// The locale the SwiftUI roots put into the environment. `.system`
    /// follows macOS; the explicit choices pin a bundled localisation.
    var locale: Locale {
        switch settings.language {
        case .system: return .autoupdatingCurrent
        case .english: return Locale(identifier: "en")
        case .chinese: return Locale(identifier: "zh-Hans")
        }
    }

    func layout(for display: DisplayInfo) -> ScreenLayout {
        if let layout = layouts[display.uuid] { return layout }
        return ScreenLayout(
            displayUUID: display.uuid,
            displayName: display.name,
            zones: LayoutTemplate.mainStack.makeZones()
        )
    }

    /// Re-read the display arrangement, seed layouts for new displays and
    /// keep remembered layouts for displays that are currently away.
    func refreshDisplays() {
        let fresh = DisplayRegistry.current()
        displays = fresh

        var changed = false
        for display in fresh {
            if layouts[display.uuid] == nil {
                layouts[display.uuid] = ScreenLayout(
                    displayUUID: display.uuid,
                    displayName: display.name,
                    zones: LayoutTemplate.mainStack.makeZones()
                )
                changed = true
            } else if layouts[display.uuid]?.displayName != display.name {
                layouts[display.uuid]?.displayName = display.name
                changed = true
            }
        }
        if changed {
            store.saveLayouts(layouts, immediately: true)
        }
        if selectedDisplayUUID == nil || !fresh.contains(where: { $0.uuid == selectedDisplayUUID }) {
            selectedDisplayUUID = fresh.first?.uuid
        }
    }

    func updateLayout(for displayUUID: String, _ mutate: (inout ScreenLayout) -> Void) {
        var layout = layouts[displayUUID] ?? ScreenLayout(
            displayUUID: displayUUID,
            displayName: displays.first(where: { $0.uuid == displayUUID })?.name ?? "Display",
            zones: []
        )
        mutate(&layout)
        layout.updatedAt = Date()
        layouts[displayUUID] = layout
        store.saveLayouts(layouts)
    }

    @discardableResult
    func addZone(to displayUUID: String, rect: NormalizedRect? = nil) -> UUID? {
        var newID: UUID?
        updateLayout(for: displayUUID) { layout in
            let startRect = rect ?? Self.cascadingRect(for: layout.zones.count)
            let zone = Zone(
                name: Self.nextZoneName(in: layout),
                rect: startRect.clamped,
                colorHex: ZonePalette.hex(at: layout.zones.count)
            )
            layout.zones.append(zone)
            newID = zone.id
        }
        return newID
    }

    func updateZone(_ zone: Zone, in displayUUID: String) {
        updateLayout(for: displayUUID) { layout in
            guard let index = layout.zones.firstIndex(where: { $0.id == zone.id }) else { return }
            layout.zones[index] = zone
        }
    }

    @discardableResult
    func duplicateZone(_ zoneID: UUID, in displayUUID: String) -> UUID? {
        var newID: UUID?
        updateLayout(for: displayUUID) { layout in
            guard let index = layout.zones.firstIndex(where: { $0.id == zoneID }) else { return }
            let source = layout.zones[index]
            var rect = source.rect
            rect.x = min(rect.x + 0.03, 1 - rect.width)
            rect.y = min(rect.y + 0.03, 1 - rect.height)
            let copy = Zone(
                name: Self.nextZoneName(in: layout),
                rect: rect.clamped,
                colorHex: ZonePalette.hex(at: layout.zones.count)
            )
            layout.zones.insert(copy, at: index + 1)
            newID = copy.id
        }
        return newID
    }

    func deleteZone(_ zoneID: UUID, in displayUUID: String) {
        updateLayout(for: displayUUID) { layout in
            layout.zones.removeAll { $0.id == zoneID }
        }
    }

    func reorderZones(in displayUUID: String, from source: Int, to destination: Int) {
        updateLayout(for: displayUUID) { layout in
            guard layout.zones.indices.contains(source) else { return }
            let zone = layout.zones.remove(at: source)
            let target = min(max(destination, 0), layout.zones.count)
            layout.zones.insert(zone, at: target)
        }
    }

    func applyTemplate(_ template: LayoutTemplate, to displayUUID: String) {
        updateLayout(for: displayUUID) { layout in
            layout.zones = template.makeZones()
        }
    }

    func resetLayout(for displayUUID: String) {
        applyTemplate(.mainStack, to: displayUUID)
    }

    func resetAllLayouts() {
        for display in displays {
            applyTemplate(.mainStack, to: display.uuid)
        }
    }

    private static func cascadingRect(for count: Int) -> NormalizedRect {
        let offset = CGFloat(count % 5) * 0.035
        return NormalizedRect(
            x: min(0.24 + offset, 0.6),
            y: min(0.22 + offset, 0.6),
            width: 0.42,
            height: 0.4
        )
    }

    private static func nextZoneName(in layout: ScreenLayout) -> String {
        var number = layout.zones.count + 1
        let existing = Set(layout.zones.map { $0.name.lowercased() })
        while existing.contains(L10n.format("Zone %d", number).lowercased()) {
            number += 1
        }
        return L10n.format("Zone %d", number)
    }

    // MARK: - Settings

    func settingsBinding<T>(_ keyPath: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(
            get: { self.settings[keyPath: keyPath] },
            set: { newValue in
                self.updateSettings { $0[keyPath: keyPath] = newValue }
            }
        )
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var next = settings
        mutate(&next)
        guard next != settings else { return }
        let themeChanged = next.theme != settings.theme
        let languageChanged = next.language != settings.language
        if languageChanged { L10n.language = next.language }
        settings = next
        store.saveSettings(next)
        if themeChanged {
            ThemeManager.current = next.theme
            NotificationCenter.default.post(name: .sparrowThemeDidChange, object: nil)
        }
        if languageChanged {
            NotificationCenter.default.post(name: .sparrowLanguageDidChange, object: nil)
        }
        HotKeyCenter.shared.reload(settings: next)
    }

    /// Returns the conflicting target when the binding is already in use.
    @discardableResult
    func setBinding(_ binding: KeyBinding?, for target: BindingTarget) -> BindingTarget? {
        if let binding, let conflict = settings.conflict(for: binding, excluding: target) {
            return conflict
        }
        updateSettings { $0.setBinding(binding, for: target) }
        return nil
    }

    /// Assigns `binding` and frees the target that previously held it. The
    /// settings UI offers this after a conflict, so customising a shortcut
    /// never dead-ends on a key someone else already owns.
    func replaceBinding(
        _ binding: KeyBinding,
        for target: BindingTarget,
        replacing conflict: BindingTarget
    ) {
        updateSettings { settings in
            settings.setBinding(nil, for: conflict)
            settings.setBinding(binding, for: target)
        }
    }

    func resetShortcuts() {
        updateSettings { $0.resetShortcuts() }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LoginItem.setEnabled(enabled)
            launchAtLoginNote = nil
            updateSettings { $0.launchAtLogin = enabled }
        } catch {
            launchAtLoginNote = L10n.format("macOS refused the login item: %@", error.localizedDescription)
            updateSettings { $0.launchAtLogin = LoginItem.isEnabled }
        }
    }

    func refreshLaunchAtLoginState() {
        if LoginItem.isEnabled != settings.launchAtLogin {
            updateSettings { $0.launchAtLogin = LoginItem.isEnabled }
        }
    }

    func markOnboarded() {
        updateSettings { $0.hasOnboarded = true }
    }

    // MARK: - Permission

    func refreshTrust() {
        let trusted = AXPermission.isTrusted
        if trusted != axTrusted { axTrusted = trusted }
    }

    func requestAccessibility() {
        AXPermission.requestPrompt()
        refreshTrust()
    }

    // MARK: - Actions

    func perform(_ target: BindingTarget) {
        switch target {
        case .slot(let index):
            applySlot(index)
        case .action(let action):
            switch action {
            case .nextZone: cycleZone(forward: true)
            case .previousZone: cycleZone(forward: false)
            case .nextDisplay: sendToNextDisplay()
            case .showZones: toggleOverlay()
            case .openEditor: openEditor()
            case .undoMove: undoMove()
            }
        }
    }

    func applySlot(_ slot: Int) {
        engine.applySlot(slot)
    }

    func cycleZone(forward: Bool) {
        engine.cycle(forward: forward)
    }

    func sendToNextDisplay() {
        engine.sendToNextDisplay()
    }

    func undoMove() {
        engine.undo()
    }

    func captureTarget() -> WindowTarget? {
        engine.captureWindow()
    }

    func apply(zone: Zone, on display: DisplayInfo, target: WindowTarget?) {
        engine.apply(zone: zone, on: display, target: target)
    }

    func previewRect(for zone: Zone, on display: DisplayInfo) -> CGRect {
        engine.targetRect(for: zone, on: display)
    }

    func showOverlay(only display: DisplayInfo? = nil) {
        ZoneOverlayController.shared.show(only: display)
    }

    func toggleOverlay() {
        ZoneOverlayController.shared.toggle()
    }

    func hideOverlay() {
        ZoneOverlayController.shared.hide()
    }

    func noteExternalApp(_ app: NSRunningApplication?) {
        guard let app else { return }
        guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        if lastExternalApp?.processIdentifier != app.processIdentifier {
            lastExternalApp = app
        }
    }

    func setStatus(_ message: String?) {
        statusClearTask?.cancel()
        statusMessage = message
        guard message != nil else { return }
        statusClearTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            self?.statusMessage = nil
        }
    }

    // MARK: - Windows

    func openEditor() {
        NotificationCenter.default.post(name: .sparrowOpenEditor, object: nil)
    }

    func openSettings() {
        NotificationCenter.default.post(name: .sparrowOpenSettings, object: nil)
    }

    func openWelcome() {
        NotificationCenter.default.post(name: .sparrowOpenWelcome, object: nil)
    }

    func quit() {
        store.flush()
        NSApp.terminate(nil)
    }
}