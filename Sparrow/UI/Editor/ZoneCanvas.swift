import AppKit
import SwiftUI

/// The interactive screen in the editor: zones drag to move, eight handles
/// resize them, edges snap to the screen and each other, ⌥ frees the drag
/// and ⇧ keeps a corner's aspect ratio.
struct ZoneCanvas: View {
    @EnvironmentObject private var state: AppState
    let display: DisplayInfo
    @Binding var selectedZoneID: UUID?

    @State private var dragSession: DragSession?
    @State private var hoveredZoneID: UUID?

    private var layout: ScreenLayout { state.layout(for: display) }
    private var zones: [Zone] { layout.zones }
    private var selectedZone: Zone? {
        guard let selectedZoneID else { return nil }
        return zones.first(where: { $0.id == selectedZoneID })
    }

    var body: some View {
        GeometryReader { geometry in
            let screen = screenRect(in: geometry.size)
            ZStack(alignment: .topLeading) {
                screenSurface(screen: screen)

                ForEach(Array(zones.enumerated()), id: \.element.id) { index, zone in
                    let zoneFrame = rect(for: zone, in: screen)
                    ZoneCanvasCard(
                        index: index,
                        zone: zone,
                        pixelSize: CGSize(
                            width: zone.rect.width * display.visibleFrame.width,
                            height: zone.rect.height * display.visibleFrame.height
                        ),
                        isSelected: selectedZoneID == zone.id,
                        isHovered: hoveredZoneID == zone.id,
                        binding: state.settings.binding(for: .slot(index + 1))
                    )
                    .frame(width: max(zoneFrame.width, 6), height: max(zoneFrame.height, 6))
                    .position(x: zoneFrame.midX, y: zoneFrame.midY)
                    .highPriorityGesture(moveGesture(for: zone, screen: screen))
                    .onTapGesture { selectedZoneID = zone.id }
                    .onHover { hovering in
                        if hovering {
                            hoveredZoneID = zone.id
                        } else if hoveredZoneID == zone.id {
                            hoveredZoneID = nil
                        }
                    }
                    .contextMenu {
                        Button("Place Focused Window") {
                            state.apply(zone: zone, on: display, target: nil)
                        }
                        Divider()
                        Button("Duplicate Zone") {
                            if let id = state.duplicateZone(zone.id, in: display.uuid) {
                                selectedZoneID = id
                            }
                        }
                        Button("Delete Zone", role: .destructive) {
                            state.deleteZone(zone.id, in: display.uuid)
                            if selectedZoneID == zone.id { selectedZoneID = nil }
                        }
                    }
                    .zIndex(1)
                }

                if let selectedZone {
                    let zoneFrame = rect(for: selectedZone, in: screen)
                    ForEach(ResizeHandle.allCases) { handle in
                        ResizeHandleView(handle: handle, isActive: dragSession?.handle == handle && dragSession?.zoneID == selectedZone.id)
                            .position(handle.point(in: zoneFrame))
                            .highPriorityGesture(resizeGesture(for: selectedZone, handle: handle, screen: screen))
                            .zIndex(3)
                    }
                }

                ForEach(dragSession?.guides ?? []) { guide in
                    GuideLine(guide: guide, screen: screen)
                        .zIndex(4)
                }

                canvasChrome(screen: screen)
                    .zIndex(5)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .contentShape(Rectangle())
            .simultaneousGesture(
                SpatialTapGesture(count: 2).onEnded { value in
                    addZone(at: value.location, screen: screen)
                }
            )
            .onTapGesture {
                selectedZoneID = nil
            }
        }
    }

    // MARK: - Screen geometry

    private func screenRect(in size: CGSize) -> CGRect {
        let inset: CGFloat = 22
        let available = CGSize(
            width: max(size.width - inset * 2, 80),
            height: max(size.height - inset * 2 - 18, 60)
        )
        var rect = MiniScreen.aspectFit(aspect: display.aspect, in: available)
        // aspectFit already centres inside `available`; rebuild the origin
        // against the full canvas so the screen is not pushed downwards.
        rect.origin = CGPoint(
            x: (size.width - rect.width) / 2,
            y: (size.height - rect.height) / 2 + 6
        )
        return rect
    }

    private func rect(for zone: Zone, in screen: CGRect) -> CGRect {
        CGRect(
            x: screen.minX + zone.rect.x * screen.width,
            y: screen.minY + zone.rect.y * screen.height,
            width: zone.rect.width * screen.width,
            height: zone.rect.height * screen.height
        )
    }

    // MARK: - Surfaces

    private func screenSurface(screen: CGRect) -> some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "0D1020"), Color(hex: "1A1E33"), Color(hex: "0A0C15")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color(hex: "3A2E6E").opacity(0.55))
                .frame(width: screen.width * 0.62)
                .blur(radius: 80)
                .offset(x: -screen.width * 0.22, y: -screen.height * 0.28)
            Circle()
                .fill(Chrome.accent.opacity(0.20))
                .frame(width: screen.width * 0.48)
                .blur(radius: 70)
                .offset(x: screen.width * 0.28, y: screen.height * 0.24)
            Canvas { context, size in
                var path = Path()
                for step in 1..<4 {
                    let x = size.width * CGFloat(step) / 4
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    let y = size.height * CGFloat(step) / 4
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(path, with: .color(.white.opacity(0.045)), lineWidth: 0.5)
            }
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.10), lineWidth: 1)
            LinearGradient(
                colors: [.white.opacity(0.08), .clear],
                startPoint: .top,
                endPoint: .center
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .frame(width: screen.width, height: screen.height)
        .position(x: screen.midX, y: screen.midY)
        .shadow(color: .black.opacity(0.42), radius: 26, y: 14)
    }

    private func canvasChrome(screen: CGRect) -> some View {
        // Sit just above the screen when there is room; otherwise overlay the
        // screen's top-left corner rather than clipping at the canvas edge.
        let overlaysScreen = screen.minY < 34
        return HStack(spacing: 6) {
            Image(systemName: "display")
                .font(.system(size: 10, weight: .semibold))
            Text(display.displayName)
                .font(.system(size: 11, weight: .semibold))
            Text("·").foregroundStyle(.quaternary)
            Text(display.resolutionText)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
            if display.isPrimary {
                Text("Primary")
                    .font(.system(size: 8.5, weight: .semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(Chrome.accent.opacity(0.16)))
                    .foregroundStyle(Chrome.accent)
            }
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background {
            Capsule(style: .continuous).fill(.regularMaterial)
        }
        .overlay {
            Capsule(style: .continuous).strokeBorder(.white.opacity(0.10), lineWidth: 0.5)
        }
        .offset(
            x: screen.minX + (overlaysScreen ? 10 : 0),
            y: overlaysScreen ? screen.minY + 10 : screen.minY - 26
        )
    }

    // MARK: - Move

    private func moveGesture(for zone: Zone, screen: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                if dragSession == nil || dragSession?.zoneID != zone.id || dragSession?.handle != nil {
                    dragSession = DragSession(zoneID: zone.id, handle: nil, startRect: zone.rect)
                    selectedZoneID = zone.id
                }
                guard let session = dragSession, session.zoneID == zone.id, session.handle == nil else { return }

                let dx = value.translation.width / screen.width
                let dy = value.translation.height / screen.height
                var rect = NormalizedRect(
                    x: session.startRect.x + dx,
                    y: session.startRect.y + dy,
                    width: session.startRect.width,
                    height: session.startRect.height
                )
                rect = clampMove(rect, screen: screen)
                let result = snapMove(rect, excluding: zone.id, screen: screen)
                dragSession?.guides = result.guides
                state.updateZone(zoneWith(zone, rect: result.rect), in: display.uuid)
            }
            .onEnded { _ in
                dragSession = nil
                hoveredZoneID = zone.id
            }
    }

    private func clampMove(_ rect: NormalizedRect, screen: CGRect) -> NormalizedRect {
        let minWidth = max(0.035, 72 / screen.width)
        let minHeight = max(0.035, 56 / screen.height)
        var width = min(max(rect.width, minWidth), 1)
        var height = min(max(rect.height, minHeight), 1)
        width = min(width, 1)
        height = min(height, 1)
        let x = min(max(rect.x, 0), 1 - width)
        let y = min(max(rect.y, 0), 1 - height)
        return NormalizedRect(x: x, y: y, width: width, height: height)
    }

    // MARK: - Resize

    private func resizeGesture(for zone: Zone, handle: ResizeHandle, screen: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                if dragSession == nil || dragSession?.zoneID != zone.id || dragSession?.handle != handle {
                    dragSession = DragSession(zoneID: zone.id, handle: handle, startRect: zone.rect)
                    selectedZoneID = zone.id
                }
                guard let session = dragSession, session.zoneID == zone.id, session.handle == handle else { return }
                let result = resizeResult(
                    start: session.startRect,
                    handle: handle,
                    translation: value.translation,
                    screen: screen,
                    excluding: zone.id
                )
                dragSession?.guides = result.guides
                state.updateZone(zoneWith(zone, rect: result.rect), in: display.uuid)
            }
            .onEnded { _ in
                dragSession = nil
                hoveredZoneID = zone.id
            }
    }

    private func resizeResult(
        start: NormalizedRect,
        handle: ResizeHandle,
        translation: CGSize,
        screen: CGRect,
        excluding id: UUID
    ) -> (rect: NormalizedRect, guides: [CanvasGuide]) {
        let dx = translation.width / screen.width
        let dy = translation.height / screen.height
        var left = start.x
        var right = start.x + start.width
        var top = start.y
        var bottom = start.y + start.height
        if handle.touchesLeft { left += dx }
        if handle.touchesRight { right += dx }
        if handle.touchesTop { top += dy }
        if handle.touchesBottom { bottom += dy }

        var guides: [CanvasGuide] = []
        let optionDown = NSEvent.modifierFlags.contains(.option)
        if !optionDown {
            let xThreshold = 7 / screen.width
            let yThreshold = 7 / screen.height
            let xs = xTargets(excluding: id)
            let ys = yTargets(excluding: id)
            if handle.touchesLeft, let target = nearest(left, xs, xThreshold) {
                left = target
                guides.append(CanvasGuide(axis: .vertical, position: target))
            }
            if handle.touchesRight, let target = nearest(right, xs, xThreshold) {
                right = target
                guides.append(CanvasGuide(axis: .vertical, position: target))
            }
            if handle.touchesTop, let target = nearest(top, ys, yThreshold) {
                top = target
                guides.append(CanvasGuide(axis: .horizontal, position: target))
            }
            if handle.touchesBottom, let target = nearest(bottom, ys, yThreshold) {
                bottom = target
                guides.append(CanvasGuide(axis: .horizontal, position: target))
            }
        }

        if handle.isCorner, NSEvent.modifierFlags.contains(.shift), start.height > 0.001, start.width > 0.001 {
            let aspect = (start.width * screen.width) / (start.height * screen.height)
            let widthSpan = max(right - left, 0.02)
            let heightSpan = (widthSpan * screen.width) / (aspect * screen.height)
            if handle.touchesTop {
                top = bottom - heightSpan
            } else {
                bottom = top + heightSpan
            }
        }

        let minWidth = max(0.035, 72 / screen.width)
        let minHeight = max(0.035, 56 / screen.height)
        if right - left < minWidth {
            if handle.touchesLeft { left = right - minWidth } else { right = left + minWidth }
        }
        if bottom - top < minHeight {
            if handle.touchesTop { top = bottom - minHeight } else { bottom = top + minHeight }
        }

        left = min(max(left, 0), 1)
        right = min(max(right, 0), 1)
        top = min(max(top, 0), 1)
        bottom = min(max(bottom, 0), 1)

        var width = max(right - left, minWidth)
        var height = max(bottom - top, minHeight)
        if left + width > 1 { left = 1 - width }
        if top + height > 1 { top = 1 - height }
        left = max(left, 0)
        top = max(top, 0)
        width = min(width, 1 - left)
        height = min(height, 1 - top)

        return (NormalizedRect(x: left, y: top, width: width, height: height), guides)
    }

    // MARK: - Snapping

    private func snapMove(_ rect: NormalizedRect, excluding id: UUID, screen: CGRect) -> (rect: NormalizedRect, guides: [CanvasGuide]) {
        guard !NSEvent.modifierFlags.contains(.option) else { return (rect, []) }
        let xThreshold = 7 / screen.width
        let yThreshold = 7 / screen.height
        let xs = xTargets(excluding: id)
        let ys = yTargets(excluding: id)

        var bestX: (delta: CGFloat, target: CGFloat)?
        for target in xs {
            for edge in [rect.x, rect.x + rect.width / 2, rect.x + rect.width] {
                let delta = target - edge
                if abs(delta) <= xThreshold, abs(delta) < abs(bestX?.delta ?? .greatestFiniteMagnitude) {
                    bestX = (delta, target)
                }
            }
        }
        var bestY: (delta: CGFloat, target: CGFloat)?
        for target in ys {
            for edge in [rect.y, rect.y + rect.height / 2, rect.y + rect.height] {
                let delta = target - edge
                if abs(delta) <= yThreshold, abs(delta) < abs(bestY?.delta ?? .greatestFiniteMagnitude) {
                    bestY = (delta, target)
                }
            }
        }

        var result = rect
        var guides: [CanvasGuide] = []
        if let bestX {
            result.x += bestX.delta
            guides.append(CanvasGuide(axis: .vertical, position: bestX.target))
        }
        if let bestY {
            result.y += bestY.delta
            guides.append(CanvasGuide(axis: .horizontal, position: bestY.target))
        }
        return (clampMove(result, screen: screen), guides)
    }

    private func xTargets(excluding id: UUID) -> [CGFloat] {
        var targets: [CGFloat] = [0, 0.5, 1]
        for zone in zones where zone.id != id {
            targets.append(zone.rect.x)
            targets.append(zone.rect.x + zone.rect.width / 2)
            targets.append(zone.rect.x + zone.rect.width)
        }
        return targets
    }

    private func yTargets(excluding id: UUID) -> [CGFloat] {
        var targets: [CGFloat] = [0, 0.5, 1]
        for zone in zones where zone.id != id {
            targets.append(zone.rect.y)
            targets.append(zone.rect.y + zone.rect.height / 2)
            targets.append(zone.rect.y + zone.rect.height)
        }
        return targets
    }

    private func nearest(_ value: CGFloat, _ targets: [CGFloat], _ threshold: CGFloat) -> CGFloat? {
        targets
            .map { ($0, abs($0 - value)) }
            .filter { $0.1 <= threshold }
            .min { $0.1 < $1.1 }?
            .0
    }

    // MARK: - Adding

    private func addZone(at point: CGPoint, screen: CGRect) {
        guard screen.contains(point) else { return }
        if let existing = zones.first(where: { rect(for: $0, in: screen).contains(point) }) {
            selectedZoneID = existing.id
            return
        }
        let normalized = CGPoint(
            x: (point.x - screen.minX) / screen.width,
            y: (point.y - screen.minY) / screen.height
        )
        let width: CGFloat = 0.28
        let height: CGFloat = 0.30
        let rect = NormalizedRect(
            x: normalized.x - width / 2,
            y: normalized.y - height / 2,
            width: width,
            height: height
        ).clamped
        if let id = state.addZone(to: display.uuid, rect: rect) {
            selectedZoneID = id
        }
    }

    private func zoneWith(_ zone: Zone, rect: NormalizedRect) -> Zone {
        var copy = zone
        copy.rect = rect.clamped
        return copy
    }
}

// MARK: - Pieces

private struct DragSession {
    let zoneID: UUID
    let handle: ResizeHandle?
    let startRect: NormalizedRect
    var guides: [CanvasGuide] = []
}

private struct CanvasGuide: Identifiable {
    enum Axis { case vertical, horizontal }
    let id = UUID()
    let axis: Axis
    let position: CGFloat
}

private enum ResizeHandle: String, CaseIterable, Identifiable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

    var id: String { rawValue }

    var touchesLeft: Bool { self == .topLeft || self == .left || self == .bottomLeft }
    var touchesRight: Bool { self == .topRight || self == .right || self == .bottomRight }
    var touchesTop: Bool { self == .topLeft || self == .top || self == .topRight }
    var touchesBottom: Bool { self == .bottomLeft || self == .bottom || self == .bottomRight }
    var isCorner: Bool {
        self == .topLeft || self == .topRight || self == .bottomLeft || self == .bottomRight
    }

    func point(in rect: CGRect) -> CGPoint {
        switch self {
        case .topLeft: return CGPoint(x: rect.minX, y: rect.minY)
        case .top: return CGPoint(x: rect.midX, y: rect.minY)
        case .topRight: return CGPoint(x: rect.maxX, y: rect.minY)
        case .right: return CGPoint(x: rect.maxX, y: rect.midY)
        case .bottomRight: return CGPoint(x: rect.maxX, y: rect.maxY)
        case .bottom: return CGPoint(x: rect.midX, y: rect.maxY)
        case .bottomLeft: return CGPoint(x: rect.minX, y: rect.maxY)
        case .left: return CGPoint(x: rect.minX, y: rect.midY)
        }
    }
}

private struct ResizeHandleView: View {
    let handle: ResizeHandle
    let isActive: Bool

    var body: some View {
        Circle()
            .fill(.white)
            .frame(width: isActive ? 11 : 8, height: isActive ? 11 : 8)
            .overlay {
                Circle().strokeBorder(Chrome.accent, lineWidth: 1.5)
            }
            .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
            .frame(width: 20, height: 20)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.1), value: isActive)
    }
}

private struct GuideLine: View {
    let guide: CanvasGuide
    let screen: CGRect

    var body: some View {
        Group {
            if guide.axis == .vertical {
                Rectangle()
                    .fill(Chrome.accent.opacity(0.9))
                    .frame(width: 1, height: screen.height)
                    .position(x: screen.minX + guide.position * screen.width, y: screen.midY)
            } else {
                Rectangle()
                    .fill(Chrome.accent.opacity(0.9))
                    .frame(width: screen.width, height: 1)
                    .position(x: screen.midX, y: screen.minY + guide.position * screen.height)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct ZoneCanvasCard: View {
    let index: Int
    let zone: Zone
    let pixelSize: CGSize
    let isSelected: Bool
    let isHovered: Bool
    let binding: KeyBinding?

    private var color: Color { Color(hex: zone.colorHex) }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let showDetails = size.width > 132 && size.height > 64
            let showName = size.width > 68 && size.height > 26
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(color.opacity(isSelected ? 0.34 : isHovered ? 0.26 : 0.19))
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(
                        isSelected ? Chrome.accent : color.opacity(isHovered ? 0.95 : 0.7),
                        lineWidth: isSelected ? 2 : 1
                    )
                LinearGradient(
                    colors: [.white.opacity(0.10), .clear],
                    startPoint: .top,
                    endPoint: .center
                )
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                if showName {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            ZoneBadge(number: index + 1, color: color, size: 19)
                            Text(zone.name)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        }
                        if showDetails {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(Int(pixelSize.width.rounded())) × \(Int(pixelSize.height.rounded())) pt")
                                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.72))
                                Text(zone.rect.summary)
                                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.5))
                            }
                        }
                    }
                    .padding(10)
                    .shadow(color: .black.opacity(0.2), radius: 1, y: 0.5)
                } else {
                    Text("\(index + 1)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(4)
                }

                if isSelected {
                    Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                } else if let binding, showDetails {
                    KeyCap(binding.displayString, compact: true)
                        .padding(7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .opacity(0.8)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .shadow(color: color.opacity(isSelected ? 0.35 : 0.12), radius: isSelected ? 16 : 6, y: 3)
        .animation(.easeOut(duration: 0.12), value: isSelected)
        .animation(.easeOut(duration: 0.12), value: isHovered)
    }
}