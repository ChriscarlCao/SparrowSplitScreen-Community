import SwiftUI

/// The glass panel under Sparrow's menu bar item: the current display, a
/// clickable map of its zones, the zone list with shortcuts, and the doors
/// to the editor and settings.
struct MenuBarView: View {
    var onPreferredHeight: (CGFloat) -> Void = { _ in }

    @EnvironmentObject private var state: AppState
    @State private var selectedUUID: String?

    private var selectedDisplay: DisplayInfo? {
        state.displays.first(where: { $0.uuid == selectedUUID }) ?? state.displays.first
    }

    private var layout: ScreenLayout? {
        selectedDisplay.map { state.layout(for: $0) }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 12) {
                header

                if let display = selectedDisplay, let layout {
                    previewCard(display: display, layout: layout)
                    displaySwitcher
                    if !state.axTrusted {
                        permissionCard
                    }
                    zoneSection(display: display, layout: layout)
                    Spacer(minLength: 0)
                    actionsRow
                } else {
                    noDisplays
                }
            }
            .padding(14)

            if let message = state.statusMessage {
                StatusToast(message: message)
                    .padding(.bottom, 48)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: Chrome.menuBarPanelSize.width)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            GeometryReader { geometry in
                Color.clear.preference(key: PanelHeightKey.self, value: geometry.size.height)
            }
        }
        .background(PanelGlassBackground())
        .tint(Chrome.accent)
        .environment(\.locale, state.locale)
        .animation(Chrome.status, value: state.statusMessage)
        .onPreferenceChange(PanelHeightKey.self) { height in
            guard height > 0 else { return }
            onPreferredHeight(height)
        }
        .onAppear {
            state.refreshDisplays()
            state.refreshTrust()
            if selectedUUID == nil {
                selectedUUID = (DisplayRegistry.underPointer(state.displays) ?? state.selectedDisplay)?.uuid
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 9) {
            SparrowAppIcon(size: 28)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .shadow(color: .black.opacity(0.16), radius: 4, y: 1.5)

            VStack(alignment: .leading, spacing: 1) {
                Text("Sparrow")
                    .font(.system(size: 13, weight: .semibold))
                Text("SPLIT SCREEN")
                    .font(.system(size: 7, weight: .semibold))
                    .tracking(1.3)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 6)

            StatusBadge(text: statusText, tint: statusTint)

            Button {
                state.openSettings()
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.icon(size: 24))
            .help("Settings")

            Button {
                state.quit()
            } label: {
                Image(systemName: "power")
            }
            .buttonStyle(.icon(size: 24))
            .help("Quit Sparrow")
        }
    }

    private var statusText: String {
        if !state.axTrusted { return L10n.t("Needs access") }
        return L10n.t("Running")
    }

    private var statusTint: Color {
        state.axTrusted ? .green : Chrome.warning
    }

    // MARK: - Preview

    private func previewCard(display: DisplayInfo, layout: ScreenLayout) -> some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.24)

            MenuBarZoneMap(
                display: display,
                layout: layout,
                slots: slotBindings(for: layout),
                onSelect: { zone in
                    state.apply(zone: zone, on: display, target: nil)
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            LinearGradient(
                colors: [.clear, .black.opacity(0.62)],
                startPoint: .center,
                endPoint: .bottom
            )

            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(display.displayName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(display.resolutionText) · \(zoneCountText(layout.zones.count))")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.white.opacity(0.74))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Button {
                    state.toggleOverlay()
                } label: {
                    Image(systemName: "eye")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .background {
                    Circle()
                        .fill(.black.opacity(0.18))
                        .glassEffect(.regular.tint(.black.opacity(0.10)), in: Circle())
                }
                .help("Show zones")
            }
            .padding(11)
        }
        .frame(height: 162)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.6)
        }
        .overlay(alignment: .topTrailing) {
            Text(L10n.t("Click a zone to place"))
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(.black.opacity(0.46), in: Capsule(style: .continuous))
                .padding(9)
        }
    }

    private func zoneCountText(_ count: Int) -> String {
        count == 1 ? L10n.t("1 zone") : L10n.format("%d zones", count)
    }

    private func slotBindings(for layout: ScreenLayout) -> [Int: KeyBinding] {
        var result: [Int: KeyBinding] = [:]
        for index in 1...max(1, min(layout.zones.count, 9)) {
            if let binding = state.settings.binding(for: .slot(index)) {
                result[index] = binding
            }
        }
        return result
    }

    // MARK: - Displays

    private var displaySwitcher: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Displays")
                    .font(.system(size: 11.5, weight: .semibold))
                Text(L10n.t("Tap a display to switch"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 6)
                Text("\(state.displays.count)")
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }

            ChipFlowLayout(spacing: 6) {
                ForEach(state.displays) { display in
                    Button {
                        withAnimation(Chrome.selection) {
                            selectedUUID = display.uuid
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "display")
                                .font(.system(size: 9, weight: .medium))
                            Text(display.displayName)
                                .lineLimit(1)
                            if display.uuid == selectedDisplay?.uuid {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(Chrome.accent)
                            }
                        }
                    }
                    .buttonStyle(.chip(active: display.uuid == selectedDisplay?.uuid))
                    .help("\(display.displayName) · \(display.subtitle)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Chrome.cardFill)
        }
    }

    // MARK: - Permission

    private var permissionCard: some View {
        HStack(spacing: 9) {
            SymbolTile(symbol: "hand.raised.fill", size: 24)
                .foregroundStyle(Chrome.warning)

            VStack(alignment: .leading, spacing: 1) {
                Text("Accessibility access needed")
                    .font(.system(size: 10.5, weight: .medium))
                Text("Sparrow needs it to move other apps' windows.")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            Button {
                state.requestAccessibility()
            } label: {
                Text("Grant")
            }
            .buttonStyle(.glassPill(height: 24))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5)
        }
    }

    // MARK: - Zones

    private func zoneSection(display: DisplayInfo, layout: ScreenLayout) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Zones")
                    .font(.system(size: 11.5, weight: .semibold))
                Text("\(layout.zones.count)")
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 6)
                Text(L10n.t("Click a row to place"))
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }

            if layout.zones.isEmpty {
                emptyZones
            } else if layout.zones.count > 4 {
                ScrollView {
                    zoneRows(display: display, layout: layout)
                }
                .scrollIndicators(.never)
                .scrollContentBackground(.hidden)
                .frame(height: 170)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Chrome.cardFill)
                }
            } else {
                zoneRows(display: display, layout: layout)
                    .background {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Chrome.cardFill)
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func zoneRows(display: DisplayInfo, layout: ScreenLayout) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(layout.zones.enumerated()), id: \.element.id) { index, zone in
                MenuBarZoneRow(
                    number: index + 1,
                    zone: zone,
                    displayName: display.displayName,
                    binding: state.settings.binding(for: .slot(index + 1)),
                    onApply: {
                        state.apply(zone: zone, on: display, target: nil)
                    }
                )
                if index < layout.zones.count - 1 {
                    DividerLine()
                        .padding(.leading, 34)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var emptyZones: some View {
        VStack(spacing: 8) {
            Text("No zones on this display yet.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Button {
                state.openEditor()
            } label: {
                Text("Open the editor")
            }
            .buttonStyle(.glassPill(height: 24))
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Chrome.cardFill)
        }
    }

    private var noDisplays: some View {
        VStack(spacing: 8) {
            Image(systemName: "display.slash")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(.tertiary)
            Text("No displays found")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private var actionsRow: some View {
        HStack(spacing: 8) {
            Button {
                state.toggleOverlay()
            } label: {
                Label("Show zones", systemImage: "eye")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassPill(prominent: true, height: 28))
            .help("Draw numbered zones over every display")

            Button {
                state.openEditor()
            } label: {
                Label("Edit layout", systemImage: "slider.horizontal.3")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassPill(height: 28))
            .help("Open the zone editor")

            Button {
                state.undoMove()
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassPill(height: 28))
            .help("Undo the last move")
        }
    }
}

private struct PanelHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Interactive map

private struct MenuBarZoneMap: View {
    let display: DisplayInfo
    let layout: ScreenLayout
    let slots: [Int: KeyBinding]
    let onSelect: (Zone) -> Void

    @State private var hoveredID: UUID?

    var body: some View {
        GeometryReader { geometry in
            let screenRect = MiniScreen.aspectFit(aspect: display.aspect, in: geometry.size)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.black.opacity(0.34), Color.black.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(.white.opacity(0.05))
                            .frame(height: 5)
                            .padding(.horizontal, 18)
                            .padding(.top, 3)
                    }
                    .frame(width: screenRect.width, height: screenRect.height)
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(.white.opacity(0.16), lineWidth: 0.6)
                    }
                    .shadow(color: .black.opacity(0.22), radius: 6, y: 2)
                    .offset(x: screenRect.minX, y: screenRect.minY)

                ForEach(Array(layout.zones.enumerated()), id: \.element.id) { index, zone in
                    let rect = mapRect(for: zone, in: screenRect)
                    MenuBarZoneCell(
                        number: index + 1,
                        zone: zone,
                        isHovered: hoveredID == zone.id
                    )
                    .frame(width: max(rect.width - 2, 1), height: max(rect.height - 2, 1))
                    .offset(x: rect.minX + 1, y: rect.minY + 1)
                    .onHover { hovering in
                        if hovering {
                            hoveredID = zone.id
                        } else if hoveredID == zone.id {
                            hoveredID = nil
                        }
                    }
                    .onTapGesture { onSelect(zone) }
                    .help(L10n.format("Move the focused window to %@", zone.name))
                }

                if layout.zones.isEmpty {
                    Text("No zones")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(width: screenRect.width, height: screenRect.height)
                        .offset(x: screenRect.minX, y: screenRect.minY)
                }
            }
        }
    }

    private func mapRect(for zone: Zone, in screenRect: CGRect) -> CGRect {
        CGRect(
            x: screenRect.minX + zone.rect.x * screenRect.width,
            y: screenRect.minY + zone.rect.y * screenRect.height,
            width: zone.rect.width * screenRect.width,
            height: zone.rect.height * screenRect.height
        )
    }
}

private struct MenuBarZoneCell: View {
    let number: Int
    let zone: Zone
    let isHovered: Bool

    private var color: Color { Color(hex: zone.colorHex) }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let showName = size.width > 62 && size.height > 26
            let showNumber = size.width > 22 && size.height > 18
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(color.opacity(isHovered ? 0.9 : 0.55))
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(.white.opacity(isHovered ? 0.9 : 0.22), lineWidth: isHovered ? 1.2 : 0.5)
                if showName {
                    HStack(spacing: 4) {
                        if showNumber {
                            Text("\(number)")
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.75))
                                .frame(width: 13, height: 13)
                                .background(Circle().fill(.white.opacity(0.9)))
                        }
                        Text(zone.name)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .shadow(color: .black.opacity(0.4), radius: 1.5, y: 0.5)
                    }
                    .padding(5)
                } else if showNumber {
                    Text("\(number)")
                        .font(.system(size: 7.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(2.5)
                }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .animation(.easeOut(duration: 0.1), value: isHovered)
    }
}

// MARK: - Layout

/// Wraps display chips onto as many lines as needed, so every connected
/// display stays visible instead of being clipped by a horizontal scroller.
private struct ChipFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = max(proposal.width ?? .infinity, 1)
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }

        let width = maxWidth.isFinite ? maxWidth : widest
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Zone row

private struct MenuBarZoneRow: View {
    let number: Int
    let zone: Zone
    let displayName: String
    let binding: KeyBinding?
    let onApply: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onApply) {
            HStack(spacing: 8) {
                ZoneBadge(number: number, color: Color(hex: zone.colorHex), size: 18)
                VStack(alignment: .leading, spacing: 0.5) {
                    Text(zone.name)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("\(zone.rect.summary) · \(displayName)")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if let binding {
                    KeyCap(binding.displayString, compact: true)
                }
                Image(systemName: "arrow.up.forward.app")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .opacity(isHovering ? 1 : 0)
            }
            .padding(.horizontal, 7)
            .frame(height: 34)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.primary.opacity(isHovering ? 0.06 : 0.001))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Chrome.hover) { isHovering = hovering }
        }
    }
}