import AppKit
import Carbon.HIToolbox

private let hotKeySignature: OSType = 0x53505257 // 'SPRW'

private let sparrowHotKeyHandler: EventHandlerUPP = { _, event, _ in
    guard let event else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr else { return status }
    let id = hotKeyID.id
    DispatchQueue.main.async {
        HotKeyCenter.shared.fire(id: id)
    }
    return noErr
}

/// Registers Sparrow's global shortcuts with Carbon's hot-key API. Carbon
/// hot keys need no Accessibility permission, but moving windows does.
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    private var eventHandler: EventHandlerRef?
    private var references: [UInt32: EventHotKeyRef] = [:]
    private var targets: [UInt32: BindingTarget] = [:]
    private var nextID: UInt32 = 1
    private var installed = false

    private(set) var failedTargets: Set<BindingTarget> = []

    func install() {
        guard !installed else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            sparrowHotKeyHandler,
            1,
            &eventType,
            nil,
            &eventHandler
        )
        installed = true
    }

    func reload(settings: AppSettings) {
        guard installed else { return }
        unregisterAll()
        for (target, binding) in settings.effectiveBindings {
            register(target: target, binding: binding)
        }
    }

    /// Recording a new combination must not be swallowed by the global hot
    /// key that currently owns it. Settings pauses every hot key while the
    /// recorder listens, then registers the resulting map again.
    func suspend() {
        unregisterAll()
    }

    func unregisterAll() {
        for reference in references.values {
            UnregisterEventHotKey(reference)
        }
        references.removeAll()
        targets.removeAll()
        failedTargets.removeAll()
        nextID = 1
    }

    private func register(target: BindingTarget, binding: KeyBinding) {
        var reference: EventHotKeyRef?
        let identifier = EventHotKeyID(signature: hotKeySignature, id: nextID)
        let status = RegisterEventHotKey(
            binding.keyCode,
            binding.carbonModifiers,
            identifier,
            GetApplicationEventTarget(),
            0,
            &reference
        )
        if status == noErr, let reference {
            references[nextID] = reference
            targets[nextID] = target
        } else {
            failedTargets.insert(target)
            NSLog("[Sparrow] Hot key \(binding.displayString) for \(target.title) failed: \(status)")
        }
        nextID += 1
    }

    fileprivate func fire(id: UInt32) {
        guard let target = targets[id] else { return }
        Task { @MainActor in
            AppState.shared.perform(target)
        }
    }

    /// For Settings: which effective bindings could not be registered.
    var failedTitles: [String] {
        failedTargets.map(\.title).sorted()
    }
}