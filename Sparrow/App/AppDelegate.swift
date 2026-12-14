import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let statusPanel = StatusPanelController()
    private var editorController: EditorWindowController?
    private var settingsController: SettingsWindowController?
    private var welcomeController: WelcomeWindowController?
    private var permissionTimer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var pendingDockHide: DispatchWorkItem?

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep NSApp.applicationIconImage in step with the bundled Icon
        // Composer asset. Without this, launch services can hand back the
        // previous flat icon until the icon cache is rebuilt.
        if let url = Bundle.main.url(forResource: "SparrowIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = icon
        }
        NSApp.setActivationPolicy(.accessory)
        buildMainMenu()
        _ = AppState.shared

        setupStatusItem()
        HotKeyCenter.shared.install()
        HotKeyCenter.shared.reload(settings: AppState.shared.settings)
        registerObservers()
        startPermissionTimer()
        AppState.shared.refreshLaunchAtLoginState()

        let arguments = CommandLine.arguments
        if !AppState.shared.settings.hasOnboarded || arguments.contains("--welcome") {
            showWelcome()
        }

        // Development launch flags, handy when checking the UI without
        // clicking through the status item:
        //   open Sparrow.app --args --open-editor
        //   open Sparrow.app --args --open-settings
        //   open Sparrow.app --args --welcome
        //   open Sparrow.app --args --show-panel
        if arguments.contains("--open-editor") {
            welcomeController?.window?.close()
            showEditor()
        } else if arguments.contains("--open-settings") {
            welcomeController?.window?.close()
            showSettings()
        }
        if arguments.contains("--show-panel"), let button = statusItem.button {
            // The run loop must be turning before the panel's fade/spring
            // animation can commit; without this the dev launch can leave the
            // panel at alpha 0.
            NSApp.activate(ignoringOtherApps: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                self.statusPanel.show(relativeTo: button)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        AppState.shared.store.flush()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        AppState.shared.refreshTrust()
    }

    // MARK: - Status item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }
        let configuration = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        let image = NSImage(systemSymbolName: "rectangle.split.2x1", accessibilityDescription: "Sparrow")?
            .withSymbolConfiguration(configuration)
        image?.isTemplate = true
        button.image = image
        button.toolTip = L10n.t("Sparrow — split screens")
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusPanel.statusItemWindow = button.window
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showStatusMenu()
        } else {
            statusPanel.toggle(relativeTo: sender)
        }
    }

    private func showStatusMenu() {
        statusPanel.hide()
        let menu = buildContextMenu()
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func buildContextMenu() -> NSMenu {
        let menu = NSMenu()
        let overlay = NSMenuItem(title: L10n.t("Show Zones"), action: #selector(menuShowOverlay), keyEquivalent: "")
        overlay.target = self
        menu.addItem(overlay)

        let editor = NSMenuItem(title: L10n.t("Edit Layouts…"), action: #selector(menuOpenEditor), keyEquivalent: "")
        editor.target = self
        menu.addItem(editor)

        let settings = NSMenuItem(title: L10n.t("Settings…"), action: #selector(menuOpenSettings), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)

        menu.addItem(.separator())

        if !AppState.shared.axTrusted {
            let grant = NSMenuItem(title: L10n.t("Grant Accessibility Access…"), action: #selector(menuGrantAccess), keyEquivalent: "")
            grant.target = self
            menu.addItem(grant)
            menu.addItem(.separator())
        }

        let quit = NSMenuItem(title: L10n.t("Quit Sparrow"), action: #selector(menuQuit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        return menu
    }

    // MARK: - Windows

    func showEditor() {
        statusPanel.hide()
        showDockPresence()
        if editorController == nil {
            editorController = EditorWindowController()
        }
        editorController?.present()
    }

    func showSettings() {
        statusPanel.hide()
        showDockPresence()
        if settingsController == nil {
            settingsController = SettingsWindowController()
        }
        settingsController?.present()
    }

    func showWelcome() {
        statusPanel.hide()
        showDockPresence()
        if welcomeController == nil {
            welcomeController = WelcomeWindowController()
        }
        welcomeController?.present()
    }

    private func closeWelcome() {
        welcomeController?.window?.close()
    }

    private var primaryWindows: [NSWindow] {
        [
            welcomeController?.window,
            editorController?.window,
            settingsController?.window
        ].compactMap { $0 }
    }

    private var hasOpenPrimaryWindow: Bool {
        primaryWindows.contains { $0.isVisible || $0.isMiniaturized }
    }

    private func showDockPresence() {
        pendingDockHide?.cancel()
        pendingDockHide = nil
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private func scheduleDockHideIfNeeded() {
        pendingDockHide?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            pendingDockHide = nil
            guard !hasOpenPrimaryWindow else { return }
            statusPanel.hide()
            NSApp.setActivationPolicy(.accessory)
        }
        pendingDockHide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    // MARK: - Menu actions

    @objc private func menuShowOverlay() {
        AppState.shared.toggleOverlay()
    }

    @objc private func menuOpenEditor() {
        showEditor()
    }

    @objc private func menuOpenSettings() {
        showSettings()
    }

    @objc private func menuShowWelcome() {
        showWelcome()
    }

    @objc private func menuGrantAccess() {
        AppState.shared.requestAccessibility()
    }

    @objc private func menuQuit() {
        AppState.shared.quit()
    }

    // MARK: - Main menu

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "Sparrow")
        appMenu.addItem(withTitle: L10n.t("About Sparrow"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let settings = NSMenuItem(title: L10n.t("Settings…"), action: #selector(menuOpenSettings), keyEquivalent: ",")
        settings.target = self
        appMenu.addItem(settings)
        let welcome = NSMenuItem(title: L10n.t("Welcome to Sparrow"), action: #selector(menuShowWelcome), keyEquivalent: "")
        welcome.target = self
        appMenu.addItem(welcome)
        appMenu.addItem(.separator())
        let hide = NSMenuItem(title: L10n.t("Hide Sparrow"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        hide.target = NSApp
        appMenu.addItem(hide)
        let hideOthers = NSMenuItem(title: L10n.t("Hide Others"), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthers)
        appMenu.addItem(withTitle: L10n.t("Show All"), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let quit = NSMenuItem(title: L10n.t("Quit Sparrow"), action: #selector(menuQuit), keyEquivalent: "q")
        quit.target = self
        appMenu.addItem(quit)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: L10n.t("Edit"))
        editMenu.addItem(withTitle: L10n.t("Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: L10n.t("Redo"), action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: L10n.t("Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: L10n.t("Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L10n.t("Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: L10n.t("Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: L10n.t("Window"))
        windowMenu.addItem(withTitle: L10n.t("Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: L10n.t("Zoom"), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowMenu.addItem(withTitle: L10n.t("Close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(.separator())
        windowMenu.addItem(withTitle: L10n.t("Bring All to Front"), action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }

    // MARK: - Observers

    private func registerObservers() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .sparrowOpenEditor, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.async { self?.showEditor() }
        })
        observers.append(center.addObserver(forName: .sparrowOpenSettings, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.async { self?.showSettings() }
        })
        observers.append(center.addObserver(forName: .sparrowOpenWelcome, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.async { self?.showWelcome() }
        })
        observers.append(center.addObserver(forName: .sparrowLanguageDidChange, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.async {
                self?.buildMainMenu()
                self?.statusItem.button?.toolTip = L10n.t("Sparrow — split screens")
            }
        })
        observers.append(center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
            DispatchQueue.main.async {
                AppState.shared.refreshDisplays()
            }
        })
        observers.append(center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { [weak self] note in
            guard let self,
                  let window = note.object as? NSWindow,
                  primaryWindows.contains(where: { $0 === window })
            else { return }
            scheduleDockHideIfNeeded()
        })

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        observers.append(workspaceCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            DispatchQueue.main.async {
                AppState.shared.noteExternalApp(app)
            }
        })
    }

    private func startPermissionTimer() {
        let timer = Timer(timeInterval: 2, repeats: true) { _ in
            DispatchQueue.main.async {
                AppState.shared.refreshTrust()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }
}
