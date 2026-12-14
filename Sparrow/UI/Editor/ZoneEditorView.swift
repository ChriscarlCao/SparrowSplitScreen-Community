import SwiftUI

/// The zone editor: displays and zone list on the left, the interactive
/// screen in the middle, exact geometry and layout tools on the right.
struct ZoneEditorView: View {
    @EnvironmentObject private var state: AppState
    @State private var selectedZoneID: UUID?

    private var display: DisplayInfo? { state.selectedDisplay }
    private var layout: ScreenLayout? { display.map { state.layout(for: $0) } }

    var body: some View {
        ZStack(alignment: .bottom) {
            WindowBackdrop()

            HStack(spacing: 0) {
                ZoneSidebar(selectedZoneID: $selectedZoneID)
                    .frame(width: Chrome.editorSidebarWidth)
                verticalDivider
                VStack(spacing: 0) {
                    editorHeader
                    Rectangle()
                        .fill(.primary.opacity(0.06))
                        .frame(height: 1)
                    canvasArea
                }
                verticalDivider
                ZoneInspector(selectedZoneID: $selectedZoneID)
                    .frame(width: Chrome.inspectorWidth)
            }

            if let message = state.statusMessage {
                StatusToast(message: message)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(minWidth: 1040, minHeight: 660)
        .tint(Chrome.accent)
        .environment(\.locale, state.locale)
        .animation(.easeOut(duration: 0.18), value: state.statusMessage)
        .onAppear {
            state.refreshDisplays()
            if state.selectedDisplayUUID == nil {
                state.selectedDisplayUUID = state.displays.first?.uuid
            }
        }
        .onChange(of: state.selectedDisplayUUID) { _, _ in
            selectedZoneID = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: .sparrowAddZone)) { _ in
            addZone()
        }
        .onDeleteCommand {
            deleteSelectedZone()
        }
        .onExitCommand {
            selectedZoneID = nil
        }
    }

    private var verticalDivider: some View {
        Rectangle()
            .fill(.primary.opacity(0.06))
            .frame(width: 1)
    }

    // MARK: - Header

    /// SuperCard-style content header: one create button, the current
    /// display's name, and only global actions on the right. Templates live
    /// in the inspector; preview is one button here.
    private var editorHeader: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(display?.displayName ?? L10n.t("Zone Editor"))
                    .font(.system(size: 17, weight: .semibold))
                    .lineLimit(1)
                if let layout {
                    Text(layout.zones.count == 1 ? L10n.t("1 zone") : L10n.format("%d zones", layout.zones.count))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                } else {
                    Text("No display")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer(minLength: 12)

            Button {
                if let display { state.showOverlay(only: display) }
            } label: {
                Image(systemName: "eye")
            }
            .buttonStyle(.icon(size: 28))
            .disabled(display == nil)
            .help("Show this display's zones over the desktop")
            .accessibilityLabel(L10n.t("Preview"))

            Button {
                state.openSettings()
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.icon(size: 28))
            .help("Settings")
            .accessibilityLabel(L10n.t("Settings"))
        }
        .padding(.leading, 20)
        .padding(.trailing, 16)
        .frame(height: 54)
        .background { WindowDragArea() }
    }

    // MARK: - Canvas

    private var canvasArea: some View {
        VStack(spacing: 0) {
            if let display {
                ZoneCanvas(display: display, selectedZoneID: $selectedZoneID)
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 8)

                Text("Drag to move · drag edges to resize · ⌥ free · ⇧ keep ratio · double-click empty space to add")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "display.slash")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text("No display connected")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    // MARK: - Actions

    private func addZone() {
        guard let display else { return }
        if let id = state.addZone(to: display.uuid) {
            selectedZoneID = id
        }
    }

    private func deleteSelectedZone() {
        guard let display, let selectedZoneID else { return }
        state.deleteZone(selectedZoneID, in: display.uuid)
        self.selectedZoneID = nil
    }
}
extension Notification.Name {
    /// Posted by the editor window's ⌘N handler (borderless windows do not
    /// reliably route SwiftUI keyboard shortcuts).
    static let sparrowAddZone = Notification.Name("SparrowAddZone")
}
