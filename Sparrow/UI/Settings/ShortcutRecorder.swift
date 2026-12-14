import AppKit
import SwiftUI

/// Records one global shortcut. Requires a command key (⌘/⌃/⌥), Escape
/// cancels, Delete clears.
struct ShortcutRecorderButton: View {
    let binding: KeyBinding?
    var isFailed: Bool = false
    var onRecord: (KeyBinding?) -> Void

    @State private var isRecording = false
    @State private var isHovering = false
    @State private var monitor: Any?
    @State private var heldModifiers: NSEvent.ModifierFlags = []

    var body: some View {
        Button {
            if isRecording { stop() } else { start() }
        } label: {
            HStack(spacing: 5) {
                if isRecording {
                    Circle()
                        .fill(Chrome.accent)
                        .frame(width: 5, height: 5)
                    Text("Press keys…")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Chrome.accent)
                } else if let binding {
                    KeyCap(binding.displayString)
                    if isHovering {
                        Image(systemName: "pencil")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                } else {
                    Text("Record")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                if isFailed, !isRecording {
                    Circle()
                        .fill(Chrome.danger)
                        .frame(width: 5, height: 5)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isRecording
                          ? Chrome.accent.opacity(0.14)
                          : .primary.opacity(isHovering ? 0.085 : 0.055))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isRecording
                            ? Chrome.accent.opacity(0.45)
                            : (isFailed ? Chrome.danger.opacity(0.42) : .primary.opacity(0.08)),
                        lineWidth: 0.5
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Chrome.hover) { isHovering = hovering }
        }
        .help(helpText)
        .onDisappear { stop() }
    }

    private var helpText: String {
        if isRecording {
            return L10n.t("Press a shortcut · esc cancels · delete clears")
        }
        if isFailed {
            return L10n.t("macOS refused this shortcut. Click and record another combination.")
        }
        return L10n.t("Click to record a shortcut. Delete clears it.")
    }

    private func start() {
        guard monitor == nil else { return }
        isRecording = true
        heldModifiers = []
        HotKeyCenter.shared.suspend()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            if event.type == .flagsChanged {
                heldModifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                return event
            }
            if event.keyCode == 53 { // escape
                stop()
                return nil
            }
            if event.keyCode == 51 || event.keyCode == 117 { // delete / forward delete
                onRecord(nil)
                stop()
                return nil
            }
            if let binding = KeyBinding.from(event: event, including: heldModifiers) {
                onRecord(binding)
                stop()
                return nil
            }
            NSSound.beep()
            return nil
        }
    }

    private func stop() {
        isRecording = false
        heldModifiers = []
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        HotKeyCenter.shared.reload(settings: AppState.shared.settings)
    }
}