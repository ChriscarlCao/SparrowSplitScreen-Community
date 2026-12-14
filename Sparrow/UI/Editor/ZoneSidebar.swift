import SwiftUI

/// Left rail of the editor: every display with its remembered layout, then
/// the zones of the selected display, reorderable by drag.
struct ZoneSidebar: View {
    @EnvironmentObject private var state: AppState
    @Binding var selectedZoneID: UUID?

    private var display: DisplayInfo? { state.selectedDisplay }
    private var layout: ScreenLayout? { display.map { state.layout(for: $0) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                displaysSection
                if let display, let layout {
                    zonesSection(display: display, layout: layout)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 42)
            .padding(.bottom, 16)
        }
        .scrollContentBackground(.hidden)
        .overlay(alignment: .top) {
            Color.clear
                .frame(height: 42)
                .background { WindowDragArea() }
        }
    }

    // MARK: - Displays

    private var displaysSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            SectionLabel("Displays", trailing: "\(state.displays.count)")
            ForEach(state.displays) { display in
                DisplaySidebarRow(
                    display: display,
                    layout: state.layout(for: display),
                    isSelected: display.uuid == state.selectedDisplay?.uuid
                ) {
                    state.selectedDisplayUUID = display.uuid
                    selectedZoneID = nil
                }
            }
        }
    }

    // MARK: - Zones

    private func zonesSection(display: DisplayInfo, layout: ScreenLayout) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(LocalizedStringKey("Zones"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("\(layout.zones.count)")
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 6)
                AddZoneChip {
                    if let id = state.addZone(to: display.uuid) {
                        selectedZoneID = id
                    }
                }
            }
            .padding(.bottom, 3)

            if layout.zones.isEmpty {
                emptyZones
            } else {
                ForEach(Array(layout.zones.enumerated()), id: \.element.id) { index, zone in
                    ZoneSidebarRow(
                        index: index,
                        zone: zone,
                        isSelected: selectedZoneID == zone.id,
                        binding: state.settings.binding(for: .slot(index + 1))
                    ) {
                        selectedZoneID = zone.id
                    } onDuplicate: {
                        if let id = state.duplicateZone(zone.id, in: display.uuid) {
                            selectedZoneID = id
                        }
                    } onDelete: {
                        state.deleteZone(zone.id, in: display.uuid)
                        if selectedZoneID == zone.id { selectedZoneID = nil }
                    } onMoveUp: {
                        guard index > 0 else { return }
                        state.reorderZones(in: display.uuid, from: index, to: index - 1)
                    } onMoveDown: {
                        guard index < layout.zones.count - 1 else { return }
                        state.reorderZones(in: display.uuid, from: index, to: index + 1)
                    }
                    .draggable(zone.id.uuidString) {
                        HStack(spacing: 6) {
                            ZoneBadge(number: index + 1, color: Color(hex: zone.colorHex), size: 18)
                            Text(zone.name)
                                .font(.system(size: 11, weight: .medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(.regularMaterial))
                        }
                    }
                    .dropDestination(for: String.self) { items, location in
                        guard let raw = items.first,
                              let sourceID = UUID(uuidString: raw),
                              let source = layout.zones.firstIndex(where: { $0.id == sourceID }) else {
                            return false
                        }
                        let target = location.y > 17 ? index + 1 : index
                        state.reorderZones(in: display.uuid, from: source, to: target)
                        return true
                    } isTargeted: { _ in }
                }
            }

            Text("Slot 1–9 shortcuts follow this order.")
                .font(.system(size: 9.5))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
    }

    private var emptyZones: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("No zones on this display.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text("Use “Add Zone” above, or pick a template in the inspector.")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.primary.opacity(0.04))
        }
    }


}

// MARK: - Display row

private struct DisplaySidebarRow: View {
    let display: DisplayInfo
    let layout: ScreenLayout
    let isSelected: Bool
    let onSelect: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 9) {
                MiniScreen(aspect: display.aspect, zones: layout.zones, cornerRadius: 4)
                    .frame(width: 44, height: 30)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(.white.opacity(0.1), lineWidth: 0.5)
                    }
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(display.displayName)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(display.subtitle)
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 6)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Color.primary.opacity(0.12) : .primary.opacity(isHovering ? 0.06 : 0.001))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Chrome.hover) { isHovering = hovering }
        }
    }
}

// MARK: - Zone row

private struct ZoneSidebarRow: View {
    let index: Int
    let zone: Zone
    let isSelected: Bool
    let binding: KeyBinding?
    let onSelect: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 8) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .opacity(isHovering ? 1 : 0.35)
                ZoneBadge(number: index + 1, color: Color(hex: zone.colorHex), size: 18)
                Text(zone.name)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(Color.primary.opacity(isSelected ? 1 : 0.92))
                    .lineLimit(1)
                Spacer(minLength: 2)
                if let binding {
                    KeyCap(binding.displayString, compact: true)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Color.primary.opacity(0.12) : .primary.opacity(isHovering ? 0.06 : 0.001))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Chrome.hover) { isHovering = hovering }
        }
        .contextMenu {
            Button("Move Up", action: onMoveUp)
            Button("Move Down", action: onMoveDown)
            Divider()
            Button("Duplicate", action: onDuplicate)
            Button("Delete", role: .destructive, action: onDelete)
        }
    }
}
/// The single add entry, where the zone list lives. A labelled chip reads
/// more clearly than a bare circular plus in the window header.
private struct AddZoneChip: View {
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.system(size: 9, weight: .bold))
                Text("Add Zone")
                    .font(.system(size: 10.5, weight: .medium))
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background {
                Capsule(style: .continuous)
                    .fill(.primary.opacity(isHovering ? 0.08 : 0.05))
            }
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Chrome.hover) { isHovering = hovering }
        }
        .help(L10n.t("Add Zone (⌘N)"))
        .accessibilityLabel(L10n.t("Add Zone"))
    }
}
