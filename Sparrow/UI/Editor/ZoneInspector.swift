import SwiftUI

/// Right rail: the selected zone's name, colour, exact geometry, shortcut
/// slot and actions — or, with nothing selected, the display's layout tools.
struct ZoneInspector: View {
    @EnvironmentObject private var state: AppState
    @Binding var selectedZoneID: UUID?

    @State private var pendingTemplate: LayoutTemplate?

    private var display: DisplayInfo? { state.selectedDisplay }
    private var layout: ScreenLayout? { display.map { state.layout(for: $0) } }
    private var zone: Zone? {
        guard let selectedZoneID, let layout else { return nil }
        return layout.zones.first(where: { $0.id == selectedZoneID })
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let display, let zone {
                        zoneDetails(display: display, zone: zone)
                    } else if let display, let layout {
                        layoutDetails(display: display, layout: layout)
                    } else {
                        Text("No display")
                            .font(Chrome.captionFont)
                            .foregroundStyle(.secondary)
                            .padding(14)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 16)
            }
            .scrollContentBackground(.hidden)
        }
        .alert(
            "Replace zones on this display?",
            isPresented: Binding(
                get: { pendingTemplate != nil },
                set: { if !$0 { pendingTemplate = nil } }
            )
        ) {
            Button("Replace", role: .destructive) {
                if let template = pendingTemplate, let display {
                    state.applyTemplate(template, to: display.uuid)
                    selectedZoneID = nil
                }
                pendingTemplate = nil
            }
            Button("Cancel", role: .cancel) {
                pendingTemplate = nil
            }
        } message: {
            Text(L10n.format("The current zones will be replaced by the %@ template.", pendingTemplate?.title ?? L10n.t("chosen")))
        }
    }

    // MARK: - Selected zone

    private func zoneDetails(display: DisplayInfo, zone: Zone) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(hex: zone.colorHex))
                    .frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(.white.opacity(0.3), lineWidth: 0.5))
                TextField("Zone name", text: nameBinding(zone, display: display))
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background {
                        RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.primary.opacity(0.05))
                    }
            }

            if let slot = slotNumber(for: zone, in: display) {
                HStack(spacing: 6) {
                    Text("Shortcut")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    KeyCap(state.settings.binding(for: .slot(slot))?.displayString ?? "—")
                    Text(L10n.format("slot %d", slot))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                }
            } else {
                Text("Beyond slot 9 — use the overlay to place this zone.")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.tertiary)
            }

            geometryCard(display: display, zone: zone)

            quickSizes(display: display, zone: zone)

            colorCard(zone: zone, display: display)

            Button {
                state.apply(zone: zone, on: display, target: nil)
            } label: {
                Label("Place Focused Window", systemImage: "arrow.up.forward.app")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(AccentPillButtonStyle())

            HStack(spacing: 7) {
                Button {
                    if let id = state.duplicateZone(zone.id, in: display.uuid) {
                        selectedZoneID = id
                    }
                } label: {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.chip)

                Button(role: .destructive) {
                    state.deleteZone(zone.id, in: display.uuid)
                    selectedZoneID = nil
                } label: {
                    Label("Delete", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.chip)
                .foregroundStyle(Chrome.danger)
            }
            .font(.system(size: 11))

            DividerLine()

            Text("Zones snap to screen edges and neighbouring zones. Hold ⌥ to move freely, ⇧ to keep a corner's aspect ratio.")
                .font(.system(size: 9.5))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func geometryCard(display: DisplayInfo, zone: Zone) -> some View {
        GlassCard(padding: 12, cornerRadius: 14, tintOpacity: 0.10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Geometry")
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text("pt")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                HStack(alignment: .top, spacing: 8) {
                    ScrubField(label: "X", value: rectBinding(zone, display: display, component: .x), range: 0...max(display.visibleFrame.width, 1))
                    ScrubField(label: "Y", value: rectBinding(zone, display: display, component: .y), range: 0...max(display.visibleFrame.height, 1))
                }
                HStack(alignment: .top, spacing: 8) {
                    ScrubField(label: "Width", value: rectBinding(zone, display: display, component: .width), range: 40...max(display.visibleFrame.width, 40))
                    ScrubField(label: "Height", value: rectBinding(zone, display: display, component: .height), range: 40...max(display.visibleFrame.height, 40))
                }
                Text("\(Int((zone.rect.x * 100).rounded()))%, \(Int((zone.rect.y * 100).rounded()))% · \(zone.rect.summary)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func quickSizes(display: DisplayInfo, zone: Zone) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Quick size")
            HStack(spacing: 5) {
                quickSizeButton("Fill height", zone: zone, display: display) { rect in
                    rect.y = 0
                    rect.height = 1
                }
                quickSizeButton("Fill width", zone: zone, display: display) { rect in
                    rect.x = 0
                    rect.width = 1
                }
                quickSizeButton("Center", zone: zone, display: display) { rect in
                    rect.x = (1 - rect.width) / 2
                    rect.y = (1 - rect.height) / 2
                }
            }
            HStack(spacing: 5) {
                quickSizeButton("Half width", zone: zone, display: display) { rect in
                    rect.width = 0.5
                    rect.x = min(rect.x, 0.5)
                }
                quickSizeButton("Half height", zone: zone, display: display) { rect in
                    rect.height = 0.5
                    rect.y = min(rect.y, 0.5)
                }
                quickSizeButton("Third", zone: zone, display: display) { rect in
                    rect.width = 1.0 / 3
                    rect.x = min(rect.x, 1 - rect.width)
                }
            }
        }
    }

    private func quickSizeButton(
        _ title: String,
        zone: Zone,
        display: DisplayInfo,
        transform: @escaping (inout NormalizedRect) -> Void
    ) -> some View {
        Button {
            mutateZone(zone.id, in: display) { current in
                transform(&current.rect)
                current.rect = current.rect.clamped
            }
        } label: {
            Text(LocalizedStringKey(title))
                .font(.system(size: 10, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
        }
        .buttonStyle(.chip)
        .overlay {
            Capsule().strokeBorder(.primary.opacity(0.08), lineWidth: 0.5)
        }
    }

    private func colorCard(zone: Zone, display: DisplayInfo) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            SectionLabel("Colour")
            HStack(spacing: 6) {
                ForEach(ZonePalette.hexes, id: \.self) { hex in
                    Button {
                        mutateZone(zone.id, in: display) { current in
                            current.colorHex = hex
                        }
                    } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 19, height: 19)
                            .overlay {
                                Circle().strokeBorder(
                                    zone.colorHex.uppercased() == hex.uppercased() ? Color.white : .clear,
                                    lineWidth: 2
                                )
                            }
                            .overlay {
                                Circle().strokeBorder(.primary.opacity(0.16), lineWidth: 0.5)
                            }
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
                ColorPicker("", selection: colorBinding(zone, display: display), supportsOpacity: false)
                    .labelsHidden()
                    .frame(width: 22, height: 22)
                    .help("Custom colour")
            }
        }
    }

    // MARK: - Layout (no selection)

    private func layoutDetails(display: DisplayInfo, layout: ScreenLayout) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Layout")
                    .font(.system(size: 15, weight: .semibold))
                Text("Nothing selected — choose a zone, or tune this display.")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            GlassCard(padding: 12, cornerRadius: 14, tintOpacity: 0.10) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Image(systemName: "display")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Chrome.accent)
                        Text(display.displayName)
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        if display.isPrimary {
                            Text("Primary")
                                .font(.system(size: 8.5, weight: .semibold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Chrome.accent.opacity(0.16)))
                                .foregroundStyle(Chrome.accent)
                        }
                    }
                    Text(display.subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Text(L10n.format("Visible area %@ · %d zones", display.resolutionText, layout.zones.count))
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    SectionLabel("Window gap")
                    Spacer()
                    Text("\(Int(state.settings.gap.rounded())) pt")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Slider(value: state.settingsBinding(\.gap), in: 0...24, step: 1)
                    .controlSize(.small)
                Text("Inset applied on every side when a window is placed.")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.tertiary)
            }

            VStack(alignment: .leading, spacing: 7) {
                SectionLabel("Templates")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)], spacing: 7) {
                    ForEach(LayoutTemplate.allCases) { template in
                        Button {
                            pendingTemplate = template
                        } label: {
                            VStack(spacing: 6) {
                                TemplateDiagram(template: template, color: Chrome.accent)
                                    .frame(width: 58, height: 34)
                                    .padding(5)
                                    .background {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.primary.opacity(0.045))
                                    }
                                Text(template.title)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background {
                                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.primary.opacity(0.03))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                state.resetLayout(for: display.uuid)
                selectedZoneID = nil
            } label: {
                Label("Reset", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.chip)

            DividerLine()

            Text("Every display keeps its own layout. Reconnect a screen and its zones return.")
                .font(.system(size: 9.5))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Bindings

    private func slotNumber(for zone: Zone, in display: DisplayInfo) -> Int? {
        guard let index = state.layout(for: display).zones.firstIndex(where: { $0.id == zone.id }) else { return nil }
        let slot = index + 1
        return slot <= 9 ? slot : nil
    }

    private func nameBinding(_ zone: Zone, display: DisplayInfo) -> Binding<String> {
        Binding(
            get: {
                state.layout(for: display).zones.first(where: { $0.id == zone.id })?.name ?? zone.name
            },
            set: { newName in
                mutateZone(zone.id, in: display) { current in
                    current.name = newName
                }
            }
        )
    }

    private func colorBinding(_ zone: Zone, display: DisplayInfo) -> Binding<Color> {
        Binding(
            get: {
                let current = state.layout(for: display).zones.first(where: { $0.id == zone.id }) ?? zone
                return Color(hex: current.colorHex)
            },
            set: { newColor in
                mutateZone(zone.id, in: display) { current in
                    current.colorHex = newColor.hexString
                }
            }
        )
    }

    private func rectBinding(_ zone: Zone, display: DisplayInfo, component: RectComponent) -> Binding<CGFloat> {
        Binding(
            get: {
                let current = state.layout(for: display).zones.first(where: { $0.id == zone.id }) ?? zone
                return component.value(of: current.rect, frame: display.visibleFrame)
            },
            set: { newValue in
                mutateZone(zone.id, in: display) { current in
                    component.set(newValue, rect: &current.rect, frame: display.visibleFrame)
                    current.rect = current.rect.clamped
                }
            }
        )
    }

    private func mutateZone(_ id: UUID, in display: DisplayInfo, _ transform: (inout Zone) -> Void) {
        guard var current = state.layout(for: display).zones.first(where: { $0.id == id }) else { return }
        transform(&current)
        state.updateZone(current, in: display.uuid)
    }
}

private enum RectComponent {
    case x, y, width, height

    func value(of rect: NormalizedRect, frame: CGRect) -> CGFloat {
        switch self {
        case .x: return rect.x * frame.width
        case .y: return rect.y * frame.height
        case .width: return rect.width * frame.width
        case .height: return rect.height * frame.height
        }
    }

    func set(_ value: CGFloat, rect: inout NormalizedRect, frame: CGRect) {
        guard frame.width > 0, frame.height > 0 else { return }
        switch self {
        case .x:
            let normalized = value / frame.width
            rect.x = min(max(normalized, 0), 1 - rect.width)
        case .y:
            let normalized = value / frame.height
            rect.y = min(max(normalized, 0), 1 - rect.height)
        case .width:
            let normalized = value / frame.width
            rect.width = min(max(normalized, 0.04), 1 - rect.x)
        case .height:
            let normalized = value / frame.height
            rect.height = min(max(normalized, 0.04), 1 - rect.y)
        }
    }
}