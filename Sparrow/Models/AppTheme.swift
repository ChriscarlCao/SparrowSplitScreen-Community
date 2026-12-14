import AppKit
import SwiftUI

/// The tint themes Sparrow offers. The design language follows Droppy Code
/// (MIT): a theme never paints flat surfaces, it tints the glass, recolours
/// the accent and supplies the status hues.
///
/// Palette hexes come from the canonical upstream palettes (Catppuccin,
/// Dracula, Tokyo Night, Nord, Gruvbox, …) so each name feels like its
/// namesake. See THIRD_PARTY_NOTICES.md.
enum AppTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark
    case catppuccinMocha
    case catppuccinLatte
    case dracula
    case tokyoNight
    case nord
    case gruvbox
    case gruvboxLight
    case oneDark
    case everforest
    case kanagawa
    case rosePine
    case solarizedDark
    case solarizedLight
    case githubDark
    case githubLight
    case ayu
    case nightOwl
    case monokai
    case claude
    case claudeLight
    case codex
    case cursor
    case matrix

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        case .catppuccinMocha: return "Catppuccin Mocha"
        case .catppuccinLatte: return "Catppuccin Latte"
        case .dracula: return "Dracula"
        case .tokyoNight: return "Tokyo Night"
        case .nord: return "Nord"
        case .gruvbox: return "Gruvbox"
        case .gruvboxLight: return "Gruvbox Light"
        case .oneDark: return "One Dark"
        case .everforest: return "Everforest"
        case .kanagawa: return "Kanagawa"
        case .rosePine: return "Rosé Pine"
        case .solarizedDark: return "Solarized Dark"
        case .solarizedLight: return "Solarized Light"
        case .githubDark: return "GitHub Dark"
        case .githubLight: return "GitHub Light"
        case .ayu: return "Ayu"
        case .nightOwl: return "Night Owl"
        case .monokai: return "Monokai"
        case .claude: return "Claude"
        case .claudeLight: return "Claude Light"
        case .codex: return "Codex"
        case .cursor: return "Cursor"
        case .matrix: return "Matrix"
        }
    }

    /// Picker subtitle, e.g. "Dark · Mauve".
    var detail: String {
        switch self {
        case .system: return L10n.t("Follows your Mac")
        case .light: return L10n.t("Light · System accent")
        case .dark: return L10n.t("Dark · System accent")
        case .catppuccinMocha: return L10n.t("Dark · Mauve")
        case .catppuccinLatte: return L10n.t("Light · Mauve")
        case .dracula: return L10n.t("Dark · Purple")
        case .tokyoNight: return L10n.t("Dark · Blue")
        case .nord: return L10n.t("Dark · Frost")
        case .gruvbox: return L10n.t("Dark · Orange")
        case .gruvboxLight: return L10n.t("Light · Rust")
        case .oneDark: return L10n.t("Dark · Blue")
        case .everforest: return L10n.t("Dark · Green")
        case .kanagawa: return L10n.t("Dark · Wave")
        case .rosePine: return L10n.t("Dark · Rose")
        case .solarizedDark: return L10n.t("Dark · Blue")
        case .solarizedLight: return L10n.t("Light · Blue")
        case .githubDark: return L10n.t("Dark · Blue")
        case .githubLight: return L10n.t("Light · Blue")
        case .ayu: return L10n.t("Dark · Amber")
        case .nightOwl: return L10n.t("Dark · Blue")
        case .monokai: return L10n.t("Dark · Pink")
        case .claude: return L10n.t("Dark · Terracotta")
        case .claudeLight: return L10n.t("Light · Terracotta")
        case .codex: return L10n.t("Dark · Magenta")
        case .cursor: return L10n.t("Dark · Frost")
        case .matrix: return L10n.t("Dark · Green")
        }
    }

    /// scheme: nil follows the system. accent nil keeps the system accent.
    /// surface always tints the glass.
    private var palette: (
        scheme: ColorScheme?, accent: String?, surface: String,
        success: String?, warning: String?, danger: String?
    ) {
        switch self {
        case .system: return (nil, nil, "1E1E20", nil, nil, nil)
        case .light: return (.light, nil, "FFFFFF", nil, nil, nil)
        case .dark: return (.dark, nil, "1E1E20", nil, nil, nil)
        case .catppuccinMocha: return (.dark, "CBA6F7", "1E1E2E", "A6E3A1", "F9E2AF", "F38BA8")
        case .catppuccinLatte: return (.light, "8839EF", "EFF1F5", "40A02B", "DF8E1D", "D20F39")
        case .dracula: return (.dark, "BD93F9", "282A36", "50FA7B", "FFB86C", "FF5555")
        case .tokyoNight: return (.dark, "7AA2F7", "1A1B26", "9ECE6A", "E0AF68", "F7768E")
        case .nord: return (.dark, "88C0D0", "2E3440", "A3BE8C", "EBCB8B", "BF616A")
        case .gruvbox: return (.dark, "FE8019", "282828", "B8BB26", "FABD2E", "FB4934")
        case .gruvboxLight: return (.light, "AF3A03", "FBF1C7", "79740E", "B57614", "9D0006")
        case .oneDark: return (.dark, "61AFEF", "282C34", "98C379", "E5C07B", "E06C75")
        case .everforest: return (.dark, "A7C080", "2D353B", "A7C080", "DBBC7F", "E67E80")
        case .kanagawa: return (.dark, "7E9CD8", "1F1F28", "98BB6C", "D7A657", "E82424")
        case .rosePine: return (.dark, "EB6F92", "191724", "9CCFD8", "F6C177", "EB6F92")
        case .solarizedDark: return (.dark, "268BD2", "002B36", "859900", "B58900", "DC322F")
        case .solarizedLight: return (.light, "268BD2", "FDF6E3", "859900", "B58900", "DC322F")
        case .githubDark: return (.dark, "4493F8", "0D1117", "3FB950", "D29922", "F85149")
        case .githubLight: return (.light, "0969DA", "FFFFFF", "1A7F37", "9A6700", "CF222E")
        case .ayu: return (.dark, "E6B450", "0F1419", "AAD94C", "FFB454", "F58572")
        case .nightOwl: return (.dark, "82AAFF", "011627", "C5E478", "ECC48D", "EF5350")
        case .monokai: return (.dark, "F92672", "272822", "A6E22E", "FD971F", "F92672")
        case .claude: return (.dark, "C15F3C", "1A1816", "51A556", "C9A227", "D97757")
        case .claudeLight: return (.light, "C15F3C", "FAF9F5", "2E7D32", "9A6700", "B3261E")
        case .codex: return (.dark, "D946EF", "101014", "3FB950", "D29922", "F85149")
        case .cursor: return (.dark, "88C0D0", "181818", "3FA266", "F1B467", "E34671")
        case .matrix: return (.dark, "00E676", "000000", "00E676", "FFD600", "FF5252")
        }
    }

    var scheme: ColorScheme? { palette.scheme }

    /// A circle running from the theme's surface into its accent, so dark
    /// themes read dark and light themes light at a glance.
    @ViewBuilder
    var swatch: some View {
        let palette = palette
        let rim = Circle().strokeBorder(Color.primary.opacity(0.22), lineWidth: 0.5)
        if self == .system {
            Circle()
                .fill(LinearGradient(
                    stops: [
                        .init(color: Color(hex: "FFFFFF"), location: 0),
                        .init(color: Color(hex: "FFFFFF"), location: 0.5),
                        .init(color: Color(hex: "1E1E20"), location: 0.5),
                        .init(color: Color(hex: "1E1E20"), location: 1),
                    ],
                    startPoint: .leading, endPoint: .trailing
                ))
                .overlay(rim)
        } else {
            let accent = palette.accent.map(Color.init(hex:)) ?? Color.accentColor
            Circle()
                .fill(LinearGradient(
                    stops: [
                        .init(color: Color(hex: palette.surface), location: 0),
                        .init(color: Color(hex: palette.surface), location: 0.42),
                        .init(color: accent, location: 1),
                    ],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .overlay(rim)
        }
    }

    var spec: ThemeSpec {
        let palette = palette
        let surfaceColor: Color
        if self == .system {
            surfaceColor = Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
                let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return isDark
                    ? NSColor(srgbRed: 0x1E / 255.0, green: 0x1E / 255.0, blue: 0x20 / 255.0, alpha: 1.0)
                    : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
            }))
        } else {
            surfaceColor = Color(hex: palette.surface)
        }
        return ThemeSpec(
            scheme: palette.scheme,
            accent: palette.accent.map(Color.init(hex:)),
            surface: surfaceColor,
            success: palette.success.map(Color.init(hex:)) ?? .green,
            warning: palette.warning.map(Color.init(hex:)) ?? .orange,
            danger: palette.danger.map(Color.init(hex:)) ?? .red
        )
    }
}

/// What a theme paints: an optional fixed color scheme, an optional accent
/// (nil keeps the system control accent), the glass tint and status hues.
struct ThemeSpec {
    var scheme: ColorScheme?
    var accent: Color?
    var surface: Color
    var success: Color
    var warning: Color
    var danger: Color
}

/// The theme every static `Chrome` color reads. Mirrored from
/// `AppSettings.theme`, which is the source of truth.
enum ThemeManager {
    static let didChange = Notification.Name("ThemeManager.didChange")

    static var current: AppTheme = .system {
        didSet {
            spec = current.spec
            NotificationCenter.default.post(name: didChange, object: nil)
        }
    }

    /// Built once per theme change; `Chrome` colors are read in many view
    /// bodies per frame, so hex parsing happens here rather than on read.
    private(set) static var spec: ThemeSpec = AppTheme.system.spec
}

extension Color {
    /// `"CBA6F7"` or `"#CBA6F7"` in sRGB.
    init(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text = String(text.dropFirst()) }
        var value: UInt64 = 0
        Scanner(string: text).scanHexInt64(&value)
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    /// Hex string in sRGB, for persisting a custom zone colour.
    var hexString: String {
        guard let converted = NSColor(self).usingColorSpace(.sRGB) else { return "5B8DEF" }
        let r = Int((converted.redComponent * 255).rounded())
        let g = Int((converted.greenComponent * 255).rounded())
        let b = Int((converted.blueComponent * 255).rounded())
        return String(format: "%02X%02X%02X", r, g, b)
    }
}
