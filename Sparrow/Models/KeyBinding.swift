import AppKit
import Carbon.HIToolbox

/// One global shortcut: a virtual key code plus device-independent modifiers.
struct KeyBinding: Codable, Hashable {
    var keyCode: UInt32
    var modifiers: UInt

    init(keyCode: UInt32, modifiers: NSEvent.ModifierFlags) {
        self.keyCode = keyCode
        self.modifiers = modifiers.intersection(.deviceIndependentFlagsMask).rawValue
    }

    var flags: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: modifiers)
    }

    /// Carbon wants its own modifier mask; the low four bits line up with
    /// the classic control/option/shift/command keys.
    var carbonModifiers: UInt32 {
        var result: UInt32 = 0
        if flags.contains(.control) { result |= UInt32(controlKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        return result
    }

    var keySymbol: String { KeyCodeNames.symbol(for: keyCode) }

    var displayString: String {
        var text = ""
        if flags.contains(.control) { text += "⌃" }
        if flags.contains(.option) { text += "⌥" }
        if flags.contains(.shift) { text += "⇧" }
        if flags.contains(.command) { text += "⌘" }
        return text + keySymbol
    }

    var hasModifier: Bool {
        !flags.intersection([.command, .control, .option]).isEmpty
    }

    /// Capture a key event from the recorder. Requires a real command key so
    /// plain typing can never become a global shortcut — function keys are
    /// the exception, because they are never part of normal text entry and
    /// make useful tiling shortcuts on their own (F1, F2, …).
    static func from(
        event: NSEvent,
        including heldModifiers: NSEvent.ModifierFlags = []
    ) -> KeyBinding? {
        // A local key monitor can occasionally report only the modifier that
        // changed last on a multi-modifier chord. The recorder tracks the
        // flagsChanged stream and passes the complete set in.
        let flags = event.modifierFlags
            .union(heldModifiers)
            .intersection(.deviceIndependentFlagsMask)
        let keyCode = UInt32(event.keyCode)
        guard !flags.intersection([.command, .control, .option]).isEmpty
                || KeyCodeNames.isFunctionKey(keyCode) else { return nil }
        let binding = KeyBinding(keyCode: keyCode, modifiers: flags)
        guard KeyCodeNames.symbol(for: binding.keyCode) != "?" else { return nil }
        return binding
    }
}

/// Human names for the virtual key codes Sparrow can bind.
enum KeyCodeNames {
    private static let names: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
        18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9",
        26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[",
        34: "I", 35: "P", 36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";",
        42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "⇥", 49: "Space",
        50: "`", 51: "⌫", 53: "⎋", 96: "F5", 97: "F6", 98: "F7", 99: "F3",
        100: "F8", 101: "F9", 103: "F11", 105: "F13", 107: "F14", 109: "F10",
        111: "F12", 113: "F15", 114: "Help", 115: "↖", 116: "⇞", 117: "⌦",
        118: "F4", 119: "↘", 120: "F2", 121: "⇟", 122: "F1",
        123: "←", 124: "→", 125: "↓", 126: "↑",
    ]

    static func symbol(for keyCode: UInt32) -> String {
        names[keyCode] ?? "?"
    }

    /// Virtual key codes for F1–F15. These may be recorded without ⌘/⌃/⌥.
    static func isFunctionKey(_ keyCode: UInt32) -> Bool {
        [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113].contains(keyCode)
    }
}

/// A command that is not tied to one zone.
enum ShortcutAction: String, Codable, CaseIterable, Identifiable, Hashable {
    case nextZone
    case previousZone
    case nextDisplay
    case showZones
    case openEditor
    case undoMove

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nextZone: return L10n.t("Next zone")
        case .previousZone: return L10n.t("Previous zone")
        case .nextDisplay: return L10n.t("Send to next display")
        case .showZones: return L10n.t("Show zone overlay")
        case .openEditor: return L10n.t("Open zone editor")
        case .undoMove: return L10n.t("Undo last move")
        }
    }

    var detail: String {
        switch self {
        case .nextZone: return L10n.t("Walk the focused window forward through every zone, across displays.")
        case .previousZone: return L10n.t("Walk the focused window back through every zone, across displays.")
        case .nextDisplay: return L10n.t("Move the focused window to the next display, keeping its relative size.")
        case .showZones: return L10n.t("Summon the numbered overlay on every display. Click a zone to place the window.")
        case .openEditor: return L10n.t("Bring up the zone editor for the current display arrangement.")
        case .undoMove: return L10n.t("Put the last window Sparrow moved back where it was.")
        }
    }

    var symbol: String {
        switch self {
        case .nextZone: return "arrow.right.to.line"
        case .previousZone: return "arrow.left.to.line"
        case .nextDisplay: return "display.2"
        case .showZones: return "rectangle.3.group"
        case .openEditor: return "slider.horizontal.3"
        case .undoMove: return "arrow.uturn.backward"
        }
    }

    static let defaultBinding: [ShortcutAction: KeyBinding] = [
        .nextZone: KeyBinding(keyCode: 124, modifiers: [.control, .option]),
        .previousZone: KeyBinding(keyCode: 123, modifiers: [.control, .option]),
        .nextDisplay: KeyBinding(keyCode: 2, modifiers: [.control, .option]),
        .showZones: KeyBinding(keyCode: 49, modifiers: [.control, .option]),
        .openEditor: KeyBinding(keyCode: 14, modifiers: [.control, .option]),
        .undoMove: KeyBinding(keyCode: 6, modifiers: [.control, .option]),
    ]
}

/// Anything a shortcut can be assigned to: a command or a numbered slot.
enum BindingTarget: Hashable {
    case action(ShortcutAction)
    case slot(Int)

    var storageKey: String {
        switch self {
        case .action(let action): return "action.\(action.rawValue)"
        case .slot(let index): return "slot.\(index)"
        }
    }

    var title: String {
        switch self {
        case .action(let action): return action.title
        case .slot(let index): return L10n.format("Zone slot %d", index)
        }
    }

    var defaultBinding: KeyBinding? {
        switch self {
        case .action(let action):
            return ShortcutAction.defaultBinding[action]
        case .slot(let index):
            guard index >= 1, index <= 9 else { return nil }
            let keyCodes: [UInt32] = [18, 19, 20, 21, 23, 22, 26, 28, 25] // 1…9
            return KeyBinding(keyCode: keyCodes[index - 1], modifiers: [.control, .option])
        }
    }

    static var all: [BindingTarget] {
        ShortcutAction.allCases.map { .action($0) } + (1...9).map { .slot($0) }
    }
}
