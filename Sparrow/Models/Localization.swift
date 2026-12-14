import Foundation

/// The interface language. `.system` follows macOS; the other cases pin the
/// app to one of the bundled localisations.
enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case system
    case english
    case chinese

    var id: String { rawValue }

    /// `nil` means "let Bundle.main choose from the system's preferences".
    var localeIdentifier: String? {
        switch self {
        case .system: return nil
        case .english: return "en"
        case .chinese: return "zh-Hans"
        }
    }

    var title: String {
        switch self {
        case .system: return L10n.t("Follow System")
        case .english: return "English"
        case .chinese: return "简体中文"
        }
    }
}

/// Localisation for strings that SwiftUI cannot resolve itself: AppKit
/// menus, window titles, model-level titles and status messages.
///
/// SwiftUI's own `Text("literal")` values are localised by the `.locale`
/// environment value, which the root views set from `AppState.locale`.
enum L10n {
    static var language: AppLanguage = .system

    private static var bundle: Bundle {
        guard let code = language.localeIdentifier,
              let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let localized = Bundle(path: path) else {
            return .main
        }
        return localized
    }

    static func t(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), arguments: arguments)
    }
}