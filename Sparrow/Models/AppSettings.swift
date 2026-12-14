import Foundation

/// Which display the numbered zone shortcuts act on.
enum ZoneTargetMode: String, Codable, CaseIterable, Identifiable {
    case focusedWindow
    case pointer
    case mainDisplay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .focusedWindow: return L10n.t("Focused window's screen")
        case .pointer: return L10n.t("Screen under the pointer")
        case .mainDisplay: return L10n.t("Main display")
        }
    }
}

/// Everything Sparrow remembers between launches: appearance, behaviour and
/// the global shortcuts. Zone layouts live in their own file.
struct AppSettings: Codable, Equatable {
    var theme: AppTheme = .system
    var language: AppLanguage = .system
    var gap: Double = 6
    var animateMoves: Bool = true
    var flashTarget: Bool = true
    var zoneTarget: ZoneTargetMode = .focusedWindow
    var launchAtLogin: Bool = false
    var hasOnboarded: Bool = false

    /// Stored overrides keyed by `BindingTarget.storageKey`.
    var actionBindings: [String: KeyBinding] = [:]
    var slotBindings: [String: KeyBinding] = [:]
    /// Shortcuts the user explicitly cleared, so the default does not return.
    var disabledBindings: Set<String> = []

    init() {}

    enum CodingKeys: String, CodingKey {
        case theme, language, gap, animateMoves, flashTarget, zoneTarget, launchAtLogin, hasOnboarded
        case actionBindings, slotBindings, disabledBindings
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        theme = try container.decodeIfPresent(AppTheme.self, forKey: .theme) ?? .system
        language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .system
        gap = try container.decodeIfPresent(Double.self, forKey: .gap) ?? 6
        animateMoves = try container.decodeIfPresent(Bool.self, forKey: .animateMoves) ?? true
        flashTarget = try container.decodeIfPresent(Bool.self, forKey: .flashTarget) ?? true
        zoneTarget = try container.decodeIfPresent(ZoneTargetMode.self, forKey: .zoneTarget) ?? .focusedWindow
        launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        hasOnboarded = try container.decodeIfPresent(Bool.self, forKey: .hasOnboarded) ?? false
        actionBindings = try container.decodeIfPresent([String: KeyBinding].self, forKey: .actionBindings) ?? [:]
        slotBindings = try container.decodeIfPresent([String: KeyBinding].self, forKey: .slotBindings) ?? [:]
        disabledBindings = try container.decodeIfPresent(Set<String>.self, forKey: .disabledBindings) ?? []
    }

    // MARK: - Shortcuts

    func binding(for target: BindingTarget) -> KeyBinding? {
        let key = target.storageKey
        if disabledBindings.contains(key) { return nil }
        if let stored = storedBinding(for: key) { return stored }
        return target.defaultBinding
    }

    private func storedBinding(for key: String) -> KeyBinding? {
        if let action = actionBindings[key] { return action }
        if let slot = slotBindings[key] { return slot }
        return nil
    }

    mutating func setBinding(_ binding: KeyBinding?, for target: BindingTarget) {
        let key = target.storageKey
        actionBindings.removeValue(forKey: key)
        slotBindings.removeValue(forKey: key)
        disabledBindings.remove(key)
        guard let binding else {
            disabledBindings.insert(key)
            return
        }
        switch target {
        case .action:
            actionBindings[key] = binding
        case .slot:
            slotBindings[key] = binding
        }
    }

    /// The other target already using `binding`, if any.
    func conflict(for binding: KeyBinding, excluding target: BindingTarget) -> BindingTarget? {
        for candidate in BindingTarget.all where candidate != target {
            if self.binding(for: candidate) == binding { return candidate }
        }
        return nil
    }

    /// Effective bindings in registration order.
    var effectiveBindings: [(BindingTarget, KeyBinding)] {
        BindingTarget.all.compactMap { target in
            guard let binding = binding(for: target) else { return nil }
            return (target, binding)
        }
    }

    mutating func resetShortcuts() {
        actionBindings = [:]
        slotBindings = [:]
        disabledBindings = []
    }
}
