import AppKit
import SwiftUI

/// Tokens and small building blocks in the Droppy Code design language
/// (MIT): Liquid Glass throughout, capsule controls, tinted glass surfaces
/// and a 26pt window radius. See THIRD_PARTY_NOTICES.md.
enum Chrome {
    // MARK: Window

    static let windowCornerRadius: CGFloat = 26
    static let sheetCornerRadius: CGFloat = 16
    static let cardCornerRadius: CGFloat = 16
    static let panelCornerRadius: CGFloat = 18
    static let trafficLightClearance: CGFloat = 78
    static let topBarHeight: CGFloat = 54
    /// The status-item panel. Shared by the panel controller and its view.
    static let menuBarPanelSize = CGSize(width: 344, height: 640)

    // MARK: Layout

    static let sidebarWidth: CGFloat = 212
    static let editorSidebarWidth: CGFloat = 220
    static let inspectorWidth: CGFloat = 280
    static let contentPadding: CGFloat = 16
    static let sectionSpacing: CGFloat = 20
    static let sectionHeaderSpacing: CGFloat = 10
    static let cardPadding: CGFloat = 16
    static let rowLeadingPadding: CGFloat = 16
    static let rowTrailingPadding: CGFloat = 12
    static let rowVerticalPadding: CGFloat = 11
    static let rowIconTextSpacing: CGFloat = 12
    static let sidebarRowHeight: CGFloat = 28
    static let sidebarRowCornerRadius: CGFloat = 7
    static let sidebarRowHorizontalPadding: CGFloat = 8
    static let sidebarListInset: CGFloat = 10
    static let sidebarSymbolSize: CGFloat = 13
    static let searchFieldHeight: CGFloat = 30

    // MARK: Rows and controls

    static let rowHeight: CGFloat = 30
    static let rowCornerRadius: CGFloat = 8
    static let controlHeight: CGFloat = 26
    static let iconFont: Font = .system(size: 12, weight: .semibold)
    static let inlineIconFont: Font = .system(size: 11, weight: .semibold)
    static let chevronFont: Font = .system(size: 8, weight: .bold)

    // MARK: Type

    static let sectionFont: Font = .system(size: 11.5, weight: .semibold)
    static let titleFont: Font = .system(size: 17, weight: .semibold)
    static let bodyFont: Font = .system(size: 12.5)
    static let captionFont: Font = .system(size: 10.5)
    static let monoFont: Font = .system(size: 11, weight: .medium, design: .monospaced)

    // MARK: Color

    static let primaryText = Color(nsColor: .labelColor)
    static let secondaryText = Color(nsColor: .secondaryLabelColor)
    private static let systemAccent = Color(nsColor: .controlAccentColor)

    static var accent: Color { ThemeManager.spec.accent ?? systemAccent }
    static var accentNSColor: NSColor { ThemeManager.spec.accent.map { NSColor($0) } ?? .controlAccentColor }
    static var success: Color { ThemeManager.spec.success }
    static var warning: Color { ThemeManager.spec.warning }
    static var danger: Color { ThemeManager.spec.danger }
    static var glassTint: Color { ThemeManager.spec.surface }

    /// Hourscape-style quiet surfaces: the glass does the work, cards are a
    /// 3% wash of the primary text colour and selections are neutral.
    static let cardFill = Color.primary.opacity(0.03)
    static let subtleFill = Color.primary.opacity(0.03)
    static let selectionFill = Color.primary.opacity(0.12)
    static let hoverFill = Color.primary.opacity(0.06)
    static let hairline = Color.primary.opacity(0.07)

    /// White on a dark accent, near-black on a light one.
    static var accentForeground: Color {
        guard let color = NSColor(accent).usingColorSpace(.sRGB) else { return .white }
        let luminance = 0.2126 * color.redComponent + 0.7152 * color.greenComponent + 0.0722 * color.blueComponent
        return luminance > 0.62 ? Color.black.opacity(0.82) : .white
    }

    static let zoneHues: [Color] = ZonePalette.hexes.map(Color.init(hex:))

    static func overlay(_ opacity: Double) -> Color { primaryText.opacity(opacity) }

    static let tileHues: [Color] = [
        Color(red: 0.345, green: 0.337, blue: 0.839),
        Color(red: 1.000, green: 0.584, blue: 0.000),
        Color(red: 0.188, green: 0.690, blue: 0.780),
        Color(red: 0.686, green: 0.322, blue: 0.871),
        Color(red: 0.204, green: 0.780, blue: 0.349),
        Color(red: 0.040, green: 0.478, blue: 1.000),
        Color(red: 0.925, green: 0.282, blue: 0.600),
        Color(red: 0.800, green: 0.565, blue: 0.145),
        Color(red: 0.353, green: 0.400, blue: 0.459),
    ]

    // MARK: Motion

    static var hover: Animation { .easeOut(duration: 0.12) }
    static var selection: Animation { .snappy(duration: 0.2) }
    static var status: Animation { .easeOut(duration: 0.18) }

    static var panelSpring: Animation {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            ? .easeOut(duration: 0.16)
            : .spring(response: 0.32, dampingFraction: 0.9)
    }
}

// MARK: - Window surfaces

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .underWindowBackground
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active
    var cornerRadius: CGFloat = 0

    func makeNSView(context: Context) -> RoundedVisualEffectView {
        let view = RoundedVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.isEmphasized = false
        view.cornerRadius = cornerRadius
        return view
    }

    func updateNSView(_ nsView: RoundedVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
        nsView.cornerRadius = cornerRadius
    }
}

/// `NSVisualEffectView` draws its material as a square layer. Clipping it from
/// SwiftUI leaves the AppKit material's own antialiased edge behind, which
/// shows up as a dark crescent inside every rounded corner. Masking the effect
/// view itself keeps the glass and its corner on the same curve.
final class RoundedVisualEffectView: NSVisualEffectView {
    var cornerRadius: CGFloat = 0 {
        didSet {
            guard oldValue != cornerRadius else { return }
            updateMask()
        }
    }

    override func layout() {
        super.layout()
        updateMask()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateMask()
    }

    private func updateMask() {
        guard bounds.width > 0, bounds.height > 0, cornerRadius > 0 else {
            maskImage = nil
            return
        }
        let radius = min(cornerRadius, min(bounds.width, bounds.height) / 2)
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        maskImage = image
    }
}

/// The window root. A dark, quiet glass wash — the Hourscape surface —
/// rather than a colourful gradient, so content stays the focus.
struct WindowBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Chrome.windowCornerRadius, style: .continuous)
        ZStack {
            // The titled window already clips its frame to the system corner
            // radius. Masking this glass to a larger radius exposes the
            // NSThemeFrame underneath as a dark crescent, so let the window
            // perform the clip and keep the 26pt scrim as the inner surface.
            VisualEffectView(
                material: .underWindowBackground,
                blendingMode: .behindWindow,
                cornerRadius: 0
            )
            shape.fill(Color.black.opacity(colorScheme == .dark ? 0.22 : 0.08))
            shape.fill(Chrome.glassTint.opacity(colorScheme == .dark ? 0.12 : 0.08))
        }
        .overlay {
            shape.strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
        }
        .ignoresSafeArea()
    }
}

/// The status-item window's glass, clipped to the panel's rounded corners.
struct PanelGlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = Chrome.panelCornerRadius

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            VisualEffectView(
                material: .popover,
                blendingMode: .behindWindow,
                cornerRadius: cornerRadius
            )
            shape.fill(Color.black.opacity(colorScheme == .dark ? 0.16 : 0.04))
            shape.fill(Chrome.glassTint.opacity(colorScheme == .dark ? 0.12 : 0.10))
        }
        .overlay {
            shape.strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.8)
        }
    }
}

/// A quiet card in the Hourscape language: a 3% primary wash, no painted
/// glass, no coloured rim. Grouped controls read as one calm surface.
struct GlassCard<Content: View>: View {
    var padding: CGFloat = Chrome.cardPadding
    var cornerRadius: CGFloat = Chrome.cardCornerRadius
    var tintOpacity: Double = 0.20
    @ViewBuilder var content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape.fill(Chrome.cardFill)
                shape.fill(Chrome.glassTint.opacity(tintOpacity * 0.10))
            }
    }
}

// MARK: - Buttons

struct ChipButtonStyle: ButtonStyle {
    var isActive = false

    func makeBody(configuration: Configuration) -> some View {
        ChipBody(configuration: configuration, isActive: isActive)
    }

    private struct ChipBody: View {
        let configuration: Configuration
        let isActive: Bool
        @State private var isHovering = false

        var body: some View {
            configuration.label
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .padding(.horizontal, 9)
                .frame(height: 25)
                .foregroundStyle(isActive ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                .background {
                    Capsule(style: .continuous).fill(fill)
                }
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(Color.primary.opacity(isActive ? 0.10 : 0.045), lineWidth: 0.5)
                }
                .contentShape(.capsule)
                .onHover { hovering in
                    withAnimation(Chrome.hover) { isHovering = hovering }
                }
                .animation(Chrome.hover, value: configuration.isPressed)
        }

        private var fill: AnyShapeStyle {
            if isActive {
                return AnyShapeStyle(Color.primary.opacity(configuration.isPressed ? 0.16 : 0.11))
            }
            if configuration.isPressed {
                return AnyShapeStyle(Color.primary.opacity(0.10))
            }
            return AnyShapeStyle(Color.primary.opacity(isHovering ? 0.06 : 0.035))
        }
    }
}

/// Droppy / Hourscape chrome capsule: regular Liquid Glass with a 30% theme
/// surface tint. Hover only brightens the label; the glass never flips to a
/// painted fill. Prominent buttons add a soft accent glow.
struct GlassPillButtonStyle: ButtonStyle {
    var prominent = false
    var height: CGFloat = 28
    var horizontalPadding: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        GlassPillBody(
            configuration: configuration,
            prominent: prominent,
            height: height,
            horizontalPadding: horizontalPadding
        )
    }

    private struct GlassPillBody: View {
        let configuration: Configuration
        let prominent: Bool
        let height: CGFloat
        let horizontalPadding: CGFloat
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovering = false

        var body: some View {
            let shape = Capsule(style: .continuous)
            let tint = Chrome.glassTint.opacity(0.30)
            let glow = prominent
                ? Chrome.accent.opacity(colorScheme == .dark ? 0.26 : 0.18)
                : .clear

            configuration.label
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .foregroundStyle(
                    isEnabled
                        ? (prominent || isHovering ? Color.primary : Color.secondary)
                        : Color.secondary
                )
                .padding(.horizontal, horizontalPadding)
                .frame(height: height)
                .background {
                    if isEnabled {
                        Color.clear
                            .glassEffect(
                                .regular.tint(tint).interactive(),
                                in: shape
                            )
                            .shadow(color: glow, radius: prominent ? 9 : 0, y: prominent ? 3 : 0)
                    }
                }
                .brightness(configuration.isPressed ? -0.06 : 0)
                .opacity(isEnabled ? 1 : 0.45)
                .contentShape(shape)
                .onHover { hovering in
                    withAnimation(Chrome.hover) { isHovering = hovering }
                }
                .animation(Chrome.hover, value: configuration.isPressed)
        }
    }
}

/// Kept as the name used across the app; now a prominent glass capsule in
/// the Hourscape language rather than a solid accent pill.
struct AccentPillButtonStyle: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        GlassPillButtonStyle(
            prominent: true,
            height: compact ? 24 : 28,
            horizontalPadding: compact ? 9 : 11
        )
        .makeBody(configuration: configuration)
    }
}

struct IconButtonStyle: ButtonStyle {
    var size: CGFloat = 28
    var isActive = false

    func makeBody(configuration: Configuration) -> some View {
        IconBody(configuration: configuration, size: size, isActive: isActive)
    }

    private struct IconBody: View {
        let configuration: Configuration
        let size: CGFloat
        let isActive: Bool
        @State private var isHovering = false

        var body: some View {
            configuration.label
                .font(Chrome.iconFont)
                .foregroundStyle(isActive ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                .frame(width: size, height: size)
                .background {
                    Circle().fill(fill)
                }
                .contentShape(Circle())
                .onHover { hovering in
                    withAnimation(Chrome.hover) { isHovering = hovering }
                }
        }

        private var fill: AnyShapeStyle {
            if isActive { return AnyShapeStyle(Color.primary.opacity(0.11)) }
            if configuration.isPressed { return AnyShapeStyle(Color.primary.opacity(0.10)) }
            return AnyShapeStyle(Color.primary.opacity(isHovering ? 0.06 : 0.001))
        }
    }
}

extension ButtonStyle where Self == ChipButtonStyle {
    static var chip: ChipButtonStyle { ChipButtonStyle() }
    static func chip(active: Bool) -> ChipButtonStyle { ChipButtonStyle(isActive: active) }
}

extension ButtonStyle where Self == GlassPillButtonStyle {
    static var glassPill: GlassPillButtonStyle { GlassPillButtonStyle() }
    static func glassPill(prominent: Bool = false, height: CGFloat = 28) -> GlassPillButtonStyle {
        GlassPillButtonStyle(prominent: prominent, height: height)
    }
}

extension ButtonStyle where Self == IconButtonStyle {
    static var icon: IconButtonStyle { IconButtonStyle() }
    static func icon(size: CGFloat, active: Bool = false) -> IconButtonStyle {
        IconButtonStyle(size: size, isActive: active)
    }
}

extension ButtonStyle where Self == AccentPillButtonStyle {
    static var accentPill: AccentPillButtonStyle { AccentPillButtonStyle() }
}

// MARK: - Small parts

struct SectionLabel: View {
    let text: String
    var trailing: String?

    init(_ text: String, trailing: String? = nil) {
        self.text = text
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(LocalizedStringKey(text))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

struct KeyCap: View {
    let text: String
    var compact = false

    init(_ text: String, compact: Bool = false) {
        self.text = text
        self.compact = compact
    }

    var body: some View {
        Text(text)
            .font(.system(size: compact ? 9 : 10, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, compact ? 4 : 5)
            .padding(.vertical, compact ? 1.5 : 2)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(.primary.opacity(0.07))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.primary.opacity(0.10), lineWidth: 0.5)
            }
    }
}

struct IconTile: View {
    let symbol: String
    let hue: Color
    var size: CGFloat = 26

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [hue.opacity(0.95), hue.opacity(0.68)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.2), radius: 1, y: 0.5)
            }
            .frame(width: size, height: size)
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .strokeBorder(.white.opacity(0.24), lineWidth: 0.5)
            }
            .shadow(color: hue.opacity(0.28), radius: 4, y: 1.5)
    }
}

/// A monochrome symbol tile in the Hourscape language. Used for feature
/// rows and sidebar affordances where the icon is not carrying zone colour.
struct SymbolTile: View {
    let symbol: String
    var size: CGFloat = 26

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(Color.primary.opacity(0.07))
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(width: size, height: size)
    }
}

/// Dot + label capsule used in window headers, matching Hourscape's
/// status badge.
struct StatusBadge: View {
    let text: String
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tint)
                .frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.primary.opacity(0.045)))
        .overlay {
            Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
    }
}

/// The real app icon, with a symbol-tile fallback for development builds.
struct SparrowAppIcon: View {
    var size: CGFloat = 28

    private static let icon: NSImage? = {
        // The production icon is the Icon Composer document, compiled to
        // SparrowIcon.icns / Assets.car. AppIcon.icns is the retired flat
        // icon and is deliberately excluded from the target; asking for it
        // first used to fall through to a LaunchServices-cached old image.
        if let url = Bundle.main.url(forResource: "SparrowIcon", withExtension: "icns"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        if let image = NSImage(named: "SparrowIcon") {
            return image
        }
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns") {
            return NSImage(contentsOf: url)
        }
        return NSApp.applicationIconImage
    }()

    var body: some View {
        Group {
            if let icon = Self.icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
            } else {
                SymbolTile(symbol: "rectangle.split.2x1", size: size)
            }
        }
        .frame(width: size, height: size)
    }
}

struct ZoneBadge: View {
    let number: Int
    let color: Color
    var size: CGFloat = 20

    var body: some View {
        Text("\(number)")
            .font(.system(size: size * 0.52, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(color))
            .overlay(Circle().strokeBorder(.white.opacity(0.28), lineWidth: 0.5))
    }
}

struct DividerLine: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.07))
            .frame(height: 1)
    }
}

struct ToggleRow: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(title))
                    .font(Chrome.bodyFont)
                    .foregroundStyle(.primary)
                if let detail {
                    Text(LocalizedStringKey(detail))
                        .font(Chrome.captionFont)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
        }
        .contentShape(Rectangle())
    }
}

struct FieldLabel: View {
    let text: String

    var body: some View {
        Text(LocalizedStringKey(text))
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)
    }
}

/// A horizontal number you can drag — an idea borrowed from the Bluma
/// reserve's "Scrub Field" (metadata only; implemented natively here).
struct ScrubField: View {
    let label: String
    @Binding var value: CGFloat
    var range: ClosedRange<CGFloat>
    var step: CGFloat = 1
    var unit: String = "pt"

    @State private var isEditing = false
    @State private var draft = ""
    @State private var dragStart: CGFloat?
    @State private var isHovering = false
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                FieldLabel(text: label)
                if isHovering && !isEditing {
                    Text("drag")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .transition(.opacity)
                }
            }
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(.primary.opacity(isHovering ? 0.08 : 0.055))
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 0.5)
                if isEditing {
                    TextField("", text: $draft)
                        .textFieldStyle(.plain)
                        .font(Chrome.monoFont)
                        .focused($isFocused)
                        .padding(.horizontal, 7)
                        .onSubmit(commit)
                        .onChange(of: isFocused) { _, focused in
                            if !focused { commit() }
                        }
                } else {
                    HStack(spacing: 2) {
                        Text("\(Int(value.rounded()))")
                            .font(Chrome.monoFont)
                            .foregroundStyle(.primary)
                            .monospacedDigit()
                        Text(unit)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.tertiary)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 7)
                }
            }
            .frame(height: 24)
            .contentShape(Rectangle())
            .onHover { hovering in
                withAnimation(Chrome.hover) { isHovering = hovering }
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { gesture in
                        guard !isEditing else { return }
                        if dragStart == nil { dragStart = value }
                        let multiplier = NSEvent.modifierFlags.contains(.shift) ? 10 : 1
                        let next = (dragStart ?? value) + gesture.translation.width * step * CGFloat(multiplier)
                        value = min(max(next.rounded(), range.lowerBound), range.upperBound)
                    }
                    .onEnded { _ in dragStart = nil }
            )
            .onTapGesture(count: 2) {
                draft = "\(Int(value.rounded()))"
                isEditing = true
                isFocused = true
            }
        }
    }

    private func commit() {
        if let parsed = Double(draft.trimmingCharacters(in: .whitespaces)) {
            value = min(max(CGFloat(parsed).rounded(), range.lowerBound), range.upperBound)
        }
        isEditing = false
    }
}

/// A mini screen used in the sidebar and the menu bar popover.
struct MiniScreen: View {
    let aspect: CGFloat
    let zones: [Zone]
    var selectedZoneID: UUID?
    var cornerRadius: CGFloat = 4
    var showsZoneNumbers = false

    var body: some View {
        GeometryReader { geometry in
            let rect = Self.aspectFit(aspect: aspect, in: geometry.size)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(LinearGradient(
                        colors: [.black.opacity(0.30), .black.opacity(0.16)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                ForEach(zones) { zone in
                    let zoneRect = CGRect(
                        x: zone.rect.x * rect.width,
                        y: zone.rect.y * rect.height,
                        width: zone.rect.width * rect.width,
                        height: zone.rect.height * rect.height
                    )
                    RoundedRectangle(cornerRadius: max(1.5, cornerRadius * 0.5), style: .continuous)
                        .fill(Color(hex: zone.colorHex).opacity(selectedZoneID == zone.id ? 0.92 : 0.62))
                        .overlay {
                            RoundedRectangle(cornerRadius: max(1.5, cornerRadius * 0.5), style: .continuous)
                                .strokeBorder(.white.opacity(selectedZoneID == zone.id ? 0.9 : 0.22), lineWidth: selectedZoneID == zone.id ? 1.2 : 0.5)
                        }
                        .frame(width: max(zoneRect.width - 1, 1), height: max(zoneRect.height - 1, 1))
                        .offset(x: zoneRect.minX + 0.5, y: zoneRect.minY + 0.5)
                }
                if showsZoneNumbers {
                    ForEach(Array(zones.enumerated()), id: \.element.id) { index, zone in
                        let zoneRect = CGRect(
                            x: zone.rect.x * rect.width,
                            y: zone.rect.y * rect.height,
                            width: zone.rect.width * rect.width,
                            height: zone.rect.height * rect.height
                        )
                        Text("\(index + 1)")
                            .font(.system(size: 6, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .offset(x: zoneRect.minX + 3, y: zoneRect.minY + 2.5)
                    }
                }
            }
            .frame(width: rect.width, height: rect.height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(0.16), lineWidth: 0.6)
            }
            .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
            .offset(x: rect.minX, y: rect.minY)
        }
    }

    static func aspectFit(aspect: CGFloat, in size: CGSize) -> CGRect {
        guard aspect > 0, size.width > 0, size.height > 0 else { return CGRect(origin: .zero, size: size) }
        let containerAspect = size.width / size.height
        if containerAspect > aspect {
            let height = size.height
            let width = height * aspect
            return CGRect(x: (size.width - width) / 2, y: 0, width: width, height: height)
        } else {
            let width = size.width
            let height = width / aspect
            return CGRect(x: 0, y: (size.height - height) / 2, width: width, height: height)
        }
    }
}

/// A tiny diagram of a layout template for menus and the inspector.
struct TemplateDiagram: View {
    let template: LayoutTemplate
    var color: Color = Chrome.accent

    var body: some View {
        GeometryReader { geometry in
            let inset: CGFloat = 2
            let size = CGSize(width: geometry.size.width - inset * 2, height: geometry.size.height - inset * 2)
            ZStack(alignment: .topLeading) {
                ForEach(Array(template.zones.enumerated()), id: \.offset) { index, entry in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(color.opacity(index == 0 ? 0.85 : 0.45))
                        .frame(
                            width: max(entry.rect.width * size.width - 1, 1),
                            height: max(entry.rect.height * size.height - 1, 1)
                        )
                        .offset(x: inset + entry.rect.x * size.width, y: inset + entry.rect.y * size.height)
                }
            }
        }
    }
}

struct StatusToast: View {
    let message: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Chrome.success)
            Text(message)
                .font(.system(size: 11.5, weight: .medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background {
            Capsule(style: .continuous)
                .fill(.regularMaterial)
        }
        .overlay {
            Capsule(style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}