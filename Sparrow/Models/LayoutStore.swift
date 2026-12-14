import Foundation

/// Disk persistence for layouts and settings.
///
/// Layouts are saved with a short debounce so dragging a zone in the editor
/// does not write on every frame; settings save immediately.
final class LayoutStore {
    let directory: URL
    private let layoutsURL: URL
    private let settingsURL: URL

    private(set) var layouts: [String: ScreenLayout] = [:]
    private(set) var settings = AppSettings()

    private var pendingSave: DispatchWorkItem?
    private let saveQueue = DispatchQueue(label: "org.sparrowsplitscreen.community.store", qos: .utility)

    private static var systemApplicationSupportDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
    }

    init(applicationSupportDirectory: URL? = nil) {
        let support = applicationSupportDirectory ?? Self.systemApplicationSupportDirectory
        // Do not automatically read, migrate or write the legacy Sparrow folder.
        let base = support.appendingPathComponent("SparrowSplitScreen Community", isDirectory: true)
        self.directory = base
        layoutsURL = base.appendingPathComponent("layouts.json")
        settingsURL = base.appendingPathComponent("settings.json")

        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)

        if let stored = Self.load([String: ScreenLayout].self, from: layoutsURL) {
            layouts = stored
        }
        if let stored = Self.load(AppSettings.self, from: settingsURL) {
            settings = stored
        }
    }

    // MARK: - Saving

    func saveLayouts(_ layouts: [String: ScreenLayout], immediately: Bool = false) {
        self.layouts = layouts
        pendingSave?.cancel()
        if immediately {
            writeLayouts(layouts)
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.writeLayouts(layouts)
        }
        pendingSave = work
        saveQueue.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func saveSettings(_ settings: AppSettings) {
        self.settings = settings
        let url = settingsURL
        saveQueue.async {
            Self.write(settings, to: url)
        }
    }

    /// Write everything pending before the app exits.
    func flush() {
        pendingSave?.cancel()
        // Drain queued writes before recording the final state and returning.
        let finalLayouts = layouts
        let finalSettings = settings
        saveQueue.sync {
            Self.write(finalLayouts, to: layoutsURL)
            Self.write(finalSettings, to: settingsURL)
        }
    }

    private func writeLayouts(_ layouts: [String: ScreenLayout]) {
        let url = layoutsURL
        saveQueue.async {
            Self.write(layouts, to: url)
        }
    }

    // MARK: - Loading

    private static func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(type, from: data)
        } catch {
            NSLog("[Sparrow] Could not read \(url.lastPathComponent): \(error). Keeping a backup.")
            let backup = url.deletingPathExtension()
                .appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: url, to: backup)
            return nil
        }
    }

    private static func write<T: Encodable>(_ value: T, to url: URL) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            NSLog("[Sparrow] Could not write \(url.lastPathComponent): \(error)")
        }
    }

    /// The folder the user can open from Settings.
    var storageFolder: URL { directory }
}
