import AppKit
import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case general
    case shortcuts
    case permissions
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return L10n.t("General")
        case .shortcuts: return L10n.t("Shortcuts")
        case .permissions: return L10n.t("Permissions")
        case .about: return L10n.t("About")
        }
    }

    var subtitle: String {
        switch self {
        case .general: return L10n.t("Appearance, window behaviour and startup.")
        case .shortcuts: return L10n.t("Every global shortcut Sparrow listens for.")
        case .permissions: return L10n.t("What macOS has to allow before windows can move.")
        case .about: return L10n.t("What this is, and what it is built on.")
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .shortcuts: return "command"
        case .permissions: return "hand.raised"
        case .about: return "info.circle"
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @State private var page: SettingsPage = .general

    var body: some View {
        ZStack {
            WindowBackdrop()
            HStack(spacing: 0) {
                sidebar
                    .frame(width: Chrome.sidebarWidth)
                Rectangle()
                    .fill(.primary.opacity(0.075))
                    .frame(width: 1)
                content
            }
        }
        .frame(minWidth: 840, minHeight: 560)
        .overlay(alignment: .top) {
            WindowDragArea()
                .frame(height: 28)
        }
        .tint(Chrome.accent)
        .environment(\.locale, state.locale)
        .onAppear {
            state.refreshTrust()
            state.refreshLaunchAtLoginState()
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .frame(height: 42)

            Text("Settings")
                .font(.system(size: 17, weight: .semibold))
                .padding(.leading, 6)
                .padding(.bottom, 14)

            ForEach(SettingsPage.allCases) { item in
                SettingsSidebarRow(
                    title: item.title,
                    symbol: item.symbol,
                    isSelected: page == item
                ) {
                    page = item
                }
            }

            Spacer(minLength: 0)

            Text("Sparrow \(versionText)")
                .font(.system(size: 9))
                .foregroundStyle(.quaternary)
                .padding(.leading, 6)
                .padding(.bottom, 14)
        }
        .padding(.horizontal, Chrome.sidebarListInset)
    }

    // MARK: - Content

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(page.title)
                        .font(.system(size: 17, weight: .semibold))
                    Text(page.subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 2)

                switch page {
                case .general:
                    GeneralSettingsPage()
                case .shortcuts:
                    ShortcutsSettingsPage()
                case .permissions:
                    PermissionsSettingsPage()
                case .about:
                    AboutSettingsPage()
                }
            }
            .padding(.horizontal, Chrome.contentPadding)
            .padding(.top, 22)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollContentBackground(.hidden)
    }

    private var versionText: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
}

// MARK: - General


// MARK: - Hourscape-style chrome

private func themeDisplayTitle(_ theme: AppTheme) -> String {
    switch theme {
    case .system: return L10n.t("System")
    case .light: return L10n.t("Light")
    case .dark: return L10n.t("Dark")
    default: return theme.displayName
    }
}

private struct SettingsSidebarRow: View {
    let title: String
    let symbol: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Chrome.sidebarRowCornerRadius, style: .continuous)
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: Chrome.sidebarSymbolSize, weight: .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .frame(width: Chrome.sidebarSymbolSize + 7)
                Text(LocalizedStringKey(title))
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
            }
            .padding(.horizontal, Chrome.sidebarRowHorizontalPadding)
            .frame(height: Chrome.sidebarRowHeight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape.fill(isSelected ? Color.primary.opacity(0.12) : (isHovering ? Color.primary.opacity(0.06) : .clear))
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.1)) { isHovering = hovering }
        }
    }
}

private struct SettingsIconTile: View {
    let symbol: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.07))
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .frame(width: 26, height: 26)
    }
}

private struct SettingsControlRow<Control: View>: View {
    let symbol: String
    let title: String
    var detail: String?
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(alignment: .center, spacing: Chrome.rowIconTextSpacing) {
            SettingsIconTile(symbol: symbol)

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 13, weight: .medium))
                if let detail, !detail.isEmpty {
                    Text(LocalizedStringKey(detail))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: Chrome.rowTrailingPadding)
            control()
        }
        .padding(.leading, Chrome.rowLeadingPadding)
        .padding(.trailing, Chrome.rowTrailingPadding)
        .padding(.vertical, Chrome.rowVerticalPadding)
    }
}


private struct SettingsGlassMenuPicker<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    @State private var isPresented = false
    @State private var isHovering = false

    private var currentTitle: String {
        options.first { $0.value == selection }?.title ?? ""
    }

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 6) {
                Text(currentTitle)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.primary.opacity(isHovering || isPresented ? 1 : 0.92))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .glassEffect(
            .regular
                .tint(Chrome.glassTint.opacity(0.30))
                .interactive(),
            in: Capsule(style: .continuous)
        )
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.1)) { isHovering = hovering }
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                        SettingsMenuRow(
                            title: option.title,
                            isChecked: option.value == selection
                        ) {
                            selection = option.value
                            isPresented = false
                        }
                    }
                }
                .padding(6)
                .frame(minWidth: 180, maxWidth: 320, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 360)
        }
    }
}

private struct SettingsMenuRow: View {
    let title: String
    let isChecked: Bool
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(isChecked ? 1 : 0)
                    .frame(width: 14)
                Text(title)
                    .font(.system(size: 13))
                    .lineLimit(1)
                Spacer(minLength: 16)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isHovering ? Color.primary.opacity(0.1) : .clear)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.1)) { isHovering = hovering }
        }
    }
}


private struct ThemePickerButton: View {
    @EnvironmentObject private var state: AppState
    @State private var isPresented = false
    @State private var isHovering = false

    private static let darkThemes = AppTheme.allCases.filter { $0.scheme == .dark }
    private static let lightThemes = AppTheme.allCases.filter { $0.scheme == .light }

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 6) {
                state.settings.theme.swatch
                    .frame(width: 14, height: 14)
                Text(verbatim: themeDisplayTitle(state.settings.theme))
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.primary.opacity(isHovering || isPresented ? 1 : 0.92))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .glassEffect(
            .regular
                .tint(Chrome.glassTint.opacity(0.30))
                .interactive(),
            in: Capsule(style: .continuous)
        )
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.1)) { isHovering = hovering }
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            ThemePopover(selection: state.settings.theme) { theme in
                state.updateSettings { $0.theme = theme }
                isPresented = false
            }
        }
        .help(L10n.t("Theme"))
    }
}

private struct ThemePopover: View {
    let selection: AppTheme
    let onSelect: (AppTheme) -> Void

    private static let darkThemes = AppTheme.allCases.filter { $0.scheme == .dark }
    private static let lightThemes = AppTheme.allCases.filter { $0.scheme == .light }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ThemePopoverRow(theme: .system, isChecked: selection == .system, onSelect: onSelect)
                ThemePopoverHeader(title: "Dark")
                ForEach(Self.darkThemes) { theme in
                    ThemePopoverRow(theme: theme, isChecked: selection == theme, onSelect: onSelect)
                }
                ThemePopoverHeader(title: "Light")
                ForEach(Self.lightThemes) { theme in
                    ThemePopoverRow(theme: theme, isChecked: selection == theme, onSelect: onSelect)
                }
            }
            .padding(6)
            .frame(minWidth: 210, maxWidth: 360, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.automatic)
        .frame(maxHeight: 460)
    }
}

private struct ThemePopoverHeader: View {
    let title: String

    var body: some View {
        Text(verbatim: title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ThemePopoverRow: View {
    let theme: AppTheme
    let isChecked: Bool
    let onSelect: (AppTheme) -> Void

    @State private var isHovering = false

    var body: some View {
        Button {
            onSelect(theme)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(isChecked ? 1 : 0)
                    .frame(width: 14)
                theme.swatch
                    .frame(width: 16, height: 16)
                Text(verbatim: themeDisplayTitle(theme))
                    .font(.system(size: 13))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 16)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isHovering ? Color.primary.opacity(0.1) : .clear)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.1)) { isHovering = hovering }
        }
    }
}

private struct GeneralSettingsPage: View {
    @EnvironmentObject private var state: AppState
    @State private var confirmResetLayouts = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            settingsSection("Language") {
                SettingsControlRow(
                    symbol: "globe",
                    title: "Interface language",
                    detail: "Changes apply immediately. Follow System uses the macOS language."
                ) {
                    SettingsGlassMenuPicker(
                        options: AppLanguage.allCases.map { ($0, $0.title) },
                        selection: state.settingsBinding(\.language)
                    )
                }
            }

            settingsSection("Appearance") {
                SettingsControlRow(
                    symbol: "paintpalette",
                    title: "Theme",
                    detail: state.settings.theme.detail
                ) {
                    ThemePickerButton()
                }
            }

            settingsSection("Behaviour") {
                SettingsControlRow(
                    symbol: "sparkles",
                    title: "Animate window moves",
                    detail: "Glide windows into their zone. Respects Reduce Motion."
                ) {
                    Toggle("", isOn: state.settingsBinding(\.animateMoves))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                }
                SettingsDivider()
                SettingsControlRow(
                    symbol: "scope",
                    title: "Flash the destination",
                    detail: "Outline the zone for a moment as the window lands."
                ) {
                    Toggle("", isOn: state.settingsBinding(\.flashTarget))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                }
                SettingsDivider()
                HStack(alignment: .top, spacing: Chrome.rowIconTextSpacing) {
                    SettingsIconTile(symbol: "rectangle.dashed")
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Window gap")
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                            Text("\(Int(state.settings.gap.rounded())) pt")
                                .font(Chrome.monoFont)
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: state.settingsBinding(\.gap), in: 0...24, step: 1)
                            .controlSize(.small)
                        Text("Inset on every side when a window is placed. 0 makes zones touch.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.leading, Chrome.rowLeadingPadding)
                .padding(.trailing, Chrome.rowTrailingPadding)
                .padding(.vertical, Chrome.rowVerticalPadding)
                SettingsDivider()
                SettingsControlRow(
                    symbol: "display",
                    title: "Zone shortcuts act on",
                    detail: "Where ⌃⌥1–9 look for the display to place into."
                ) {
                    SettingsGlassMenuPicker(
                        options: ZoneTargetMode.allCases.map { ($0, $0.title) },
                        selection: state.settingsBinding(\.zoneTarget)
                    )
                }
            }

            settingsSection("Startup") {
                SettingsControlRow(
                    symbol: "power",
                    title: "Launch at login",
                    detail: "Sparrow lives in the menu bar and starts with your Mac."
                ) {
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { state.settings.launchAtLogin },
                            set: { state.setLaunchAtLogin($0) }
                        )
                    )
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                }
                if let note = state.launchAtLoginNote {
                    SettingsDivider()
                    SettingsRow {
                        Text(note)
                            .font(.system(size: 10))
                            .foregroundStyle(Chrome.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            settingsSection("Layouts", subtitle: "Every display keeps its own zones, even while disconnected.") {
                SettingsControlRow(
                    symbol: "arrow.counterclockwise",
                    title: "Reset every layout",
                    detail: "Replaces all displays with the Main + stack starter."
                ) {
                    Button {
                        confirmResetLayouts = true
                    } label: {
                        Text("Reset…")
                            .foregroundStyle(Chrome.danger)
                    }
                    .buttonStyle(.glassPill(height: 24))
                }
                SettingsDivider()
                SettingsControlRow(
                    symbol: "folder",
                    title: "Storage",
                    detail: state.store.storageFolder.path
                ) {
                    Button {
                        NSWorkspace.shared.open(state.store.storageFolder)
                    } label: {
                        Text("Reveal")
                    }
                    .buttonStyle(.glassPill(height: 24))
                }
            }
        }
        .alert("Reset every display's layout?", isPresented: $confirmResetLayouts) {
            Button("Reset All", role: .destructive) {
                state.resetAllLayouts()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All zones on all displays will be replaced by the Main + stack starter. This cannot be undone.")
        }
    }
}

// MARK: - Shortcuts

private struct ShortcutsSettingsPage: View {
    @EnvironmentObject private var state: AppState
    @State private var conflictMessage: String?
    @State private var pendingSwap: PendingShortcutSwap?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 8) {
                Image(systemName: "keyboard")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("Click a keycap to record a new shortcut. Stack ⌃⌥⇧⌘ plus one main key; Delete clears it. If a key is taken, Sparrow offers to replace the old binding.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 2)

            if let conflictMessage {
                HStack(spacing: 7) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Chrome.warning)
                    Text(conflictMessage)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(10)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Chrome.warning.opacity(0.10))
                }
            }

            if !HotKeyCenter.shared.failedTitles.isEmpty {
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "xmark.octagon.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Chrome.danger)
                    Text(L10n.format(
                        "macOS refused these shortcuts (likely already taken): %@. Click a marked keycap and record different keys.",
                        HotKeyCenter.shared.failedTitles.joined(separator: ", ")
                    ))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(10)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Chrome.danger.opacity(0.08))
                }
            }

            settingsSection("Zone slots", subtitle: "Slots map to the zone order of the display the shortcut acts on.") {
                ForEach(1...9, id: \.self) { slot in
                    SettingsRow {
                        shortcutRow(
                            symbol: "square.grid.2x2",
                            title: L10n.format("Zone slot %d", slot),
                            detail: L10n.format("Places the focused window in zone %d of the target display.", slot),
                            target: .slot(slot)
                        )
                    }
                    if slot < 9 { SettingsDivider() }
                }
            }

            settingsSection("Commands") {
                ForEach(Array(ShortcutAction.allCases.enumerated()), id: \.element.id) { index, action in
                    SettingsRow {
                        shortcutRow(
                            symbol: action.symbol,
                            title: action.title,
                            detail: action.detail,
                            target: .action(action)
                        )
                    }
                    if index < ShortcutAction.allCases.count - 1 { SettingsDivider() }
                }
            }

            HStack {
                Button {
                    state.resetShortcuts()
                    conflictMessage = nil
                } label: {
                    Label("Reset all shortcuts", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.glassPill(height: 26))
                Spacer()
            }
        }
        .alert(
            L10n.t("Shortcut already in use"),
            isPresented: Binding(
                get: { pendingSwap != nil },
                set: { if !$0 { pendingSwap = nil } }
            )
        ) {
            Button(L10n.t("Replace"), role: .destructive) {
                if let pendingSwap {
                    state.replaceBinding(
                        pendingSwap.binding,
                        for: pendingSwap.target,
                        replacing: pendingSwap.conflict
                    )
                }
                pendingSwap = nil
                conflictMessage = nil
            }
            Button(L10n.t("Cancel"), role: .cancel) {
                pendingSwap = nil
            }
        } message: {
            if let pendingSwap {
                Text(L10n.format(
                    "%@ is already used by %@. Replace it? The other shortcut will be cleared.",
                    pendingSwap.binding.displayString,
                    pendingSwap.conflict.title
                ))
            }
        }
    }

    private func shortcutRow(symbol: String, title: String, detail: String, target: BindingTarget) -> some View {
        HStack(alignment: .center, spacing: 11) {
            SettingsIconTile(symbol: symbol)
            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(Chrome.bodyFont)
                Text(detail)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                ShortcutRecorderButton(
                    binding: state.settings.binding(for: target),
                    isFailed: HotKeyCenter.shared.failedTargets.contains(target)
                ) { newBinding in
                    if let newBinding,
                       let conflict = state.setBinding(newBinding, for: target) {
                        pendingSwap = PendingShortcutSwap(
                            binding: newBinding,
                            target: target,
                            conflict: conflict
                        )
                        NSSound.beep()
                    } else {
                        conflictMessage = nil
                        pendingSwap = nil
                    }
                }

                if state.settings.binding(for: target) != nil {
                    Button {
                        _ = state.setBinding(nil, for: target)
                        conflictMessage = nil
                    } label: {
                        Image(systemName: "xmark.circle")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.tertiary)
                            .frame(width: 18, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(L10n.t("Clear shortcut"))
                }
            }
        }
    }
}

private struct PendingShortcutSwap: Identifiable {
    let id = UUID()
    let binding: KeyBinding
    let target: BindingTarget
    let conflict: BindingTarget
}

// MARK: - Permissions

private struct PermissionsSettingsPage: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            settingsSection("Accessibility") {
                SettingsRow {
                    HStack(alignment: .top, spacing: 12) {
                        SettingsIconTile(symbol: state.axTrusted ? "checkmark.shield" : "hand.raised")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(LocalizedStringKey(state.axTrusted ? "Accessibility access is granted." : "Accessibility access is not granted."))
                                .font(.system(size: 12.5, weight: .semibold))
                            Text(LocalizedStringKey(state.axTrusted
                                 ? "Sparrow can read and place windows on every display."
                                 : "Sparrow needs this permission to move other apps' windows. Global shortcuts and the overlay work without it; placing windows does not."))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 6)
                        Circle()
                            .fill(state.axTrusted ? Chrome.success : Chrome.warning)
                            .frame(width: 7, height: 7)
                            .padding(.top, 6)
                    }
                }
                SettingsDivider()
                SettingsRow {
                    HStack(spacing: 8) {
                        Button {
                            state.requestAccessibility()
                        } label: {
                            Text(LocalizedStringKey(state.axTrusted ? "Granted" : "Request Access"))
                        }
                        .buttonStyle(.glassPill(prominent: true, height: 26))
                        .disabled(state.axTrusted)

                        Button {
                            AXPermission.openSystemSettings()
                        } label: {
                            Text("Open System Settings")
                        }
                        .buttonStyle(.glassPill(height: 26))

                        Spacer()

                        Button {
                            state.refreshTrust()
                        } label: {
                            Label("Recheck", systemImage: "arrow.clockwise")
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .buttonStyle(.chip)
                    }
                }
            }

            settingsSection("Not needed") {
                SettingsRow {
                    VStack(alignment: .leading, spacing: 5) {
                        permissionNote("Screen Recording", "Sparrow draws zones itself; it never captures your screen.")
                        permissionNote("Full Disk Access", "Layouts and settings live in your Application Support folder.")
                        permissionNote("Input Monitoring", "Global hot keys use Carbon, not an event tap.")
                    }
                }
            }

            settingsSection("Onboarding") {
                SettingsRow {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Welcome window")
                                .font(Chrome.bodyFont)
                            Text("Reopen the introduction and permission walkthrough.")
                                .font(Chrome.captionFont)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            state.openWelcome()
                        } label: {
                            Text("Show")
                        }
                        .buttonStyle(.glassPill(height: 24))
                    }
                }
            }
        }
    }

    private func permissionNote(_ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: "minus")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.tertiary)
            VStack(alignment: .leading, spacing: 1) {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 10.5, weight: .medium))
                Text(LocalizedStringKey(detail))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - About

private struct AboutSettingsPage: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            settingsSection("Sparrow") {
                SettingsRow {
                    HStack(alignment: .center, spacing: 14) {
                        if let icon = NSApp.applicationIconImage {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 58, height: 58)
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        } else {
                            IconTile(symbol: "rectangle.split.2x1", hue: Chrome.accent, size: 58)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Sparrow")
                                .font(.system(size: 18, weight: .semibold))
                            Text(L10n.format("Version %@ · Native SwiftUI for macOS 26+", versionText))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                            Text("Fixed zones for every display, arranged exactly how you work.")
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }
                        Spacer()
                    }
                }
            }

            settingsSection("Credits", subtitle: "Sparrow stands on two MIT-licensed references and the local component reserve.") {
                creditRow(
                    title: "Rectangle",
                    detail: "The window-movement model: Accessibility frames, screen detection, gap handling and a careful animator.",
                    url: "https://github.com/rxhanson/Rectangle"
                )
                SettingsDivider()
                creditRow(
                    title: "Droppy Code",
                    detail: "The design language: Liquid Glass surfaces, capsule controls, tinted themes and settings tiles.",
                    url: "https://github.com/kalki-kgp/droppy-code"
                )
                SettingsDivider()
                creditRow(
                    title: "Local component reserve",
                    detail: "Selection notes from liquid-glass, transitions-ui-reserve and Bluma informed the glass treatment and the scrub-style number fields.",
                    url: nil
                )
            }

            settingsSection("Storage") {
                SettingsControlRow(
                    symbol: "folder",
                    title: "Layouts and settings",
                    detail: state.store.storageFolder.path
                ) {
                    Button {
                        NSWorkspace.shared.open(state.store.storageFolder)
                    } label: {
                        Text("Reveal")
                    }
                    .buttonStyle(.glassPill(height: 24))
                }
            }

            Text("Made for Chriscarl. Built with inspiration from Rectangle and Droppy Code; see THIRD_PARTY_NOTICES.md in the source.")
                .font(.system(size: 9))
                .foregroundStyle(.quaternary)
        }
    }

    private func creditRow(title: String, detail: String, url: String?) -> some View {
        SettingsRow {
            HStack(alignment: .top, spacing: Chrome.rowIconTextSpacing) {
                SettingsIconTile(symbol: "curlybraces")
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(LocalizedStringKey(title))
                            .font(.system(size: 13, weight: .medium))
                        if let url, let link = URL(string: url) {
                            Link("GitHub", destination: link)
                                .font(.system(size: 10, weight: .medium))
                        }
                    }
                    Text(LocalizedStringKey(detail))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
        }
    }

    private var versionText: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
}

// MARK: - Shared pieces

private struct SettingsRow<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(.leading, Chrome.rowLeadingPadding)
            .padding(.trailing, Chrome.rowTrailingPadding)
            .padding(.vertical, Chrome.rowVerticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.07))
            .frame(height: 0.5)
            .padding(.leading, Chrome.rowLeadingPadding)
    }
}

private func settingsSection<Content: View>(
    _ title: String,
    subtitle: String? = nil,
    @ViewBuilder content: @escaping () -> Content
) -> some View {
    VStack(alignment: .leading, spacing: Chrome.sectionHeaderSpacing) {
        Text(LocalizedStringKey(title))
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
        if let subtitle {
            Text(LocalizedStringKey(subtitle))
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .padding(.bottom, 1)
        }
        GlassCard(padding: 0, cornerRadius: 16, tintOpacity: 0.10) {
            VStack(spacing: 0) {
                content()
            }
        }
    }
}