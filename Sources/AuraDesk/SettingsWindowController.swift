import AppKit
import SwiftUI
import AuraDeskCore

/// 设置窗口：NSWindow + NSHostingView(SwiftUI)
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let store: AppStore
    private let actions: SettingsActions
    private var window: NSWindow?
    private var stateObserver: NSObjectProtocol?

    init(store: AppStore, actions: SettingsActions) {
        self.store = store
        self.actions = actions
        super.init()
        stateObserver = NotificationCenter.default.addObserver(
            forName: .auraDeskStateDidChange, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.applyWindowTheme() }
        }
    }

    deinit {
        if let observer = stateObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func show() {
        if window == nil {
            createWindow()
        }
        applyWindowTheme()
        window?.makeKeyAndOrderFront(nil)
        AppActivation.activate()
    }

    private func createWindow() {
        let hosting = NSHostingView(rootView: SettingsView(store: store, actions: actions))
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 660, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "AuraDesk 设置"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isReleasedWhenClosed = false
        win.isMovableByWindowBackground = true
        win.contentView = hosting
        win.delegate = self
        win.setFrameAutosaveName("AuraDeskSettingsWindow")
        win.center()
        window = win
    }

    private func applyWindowTheme() {
        guard let window = window else { return }
        switch store.state.settings.settingsTheme {
        case .light:
            window.appearance = NSAppearance(named: .aqua)
        case .dark:
            window.appearance = NSAppearance(named: .darkAqua)
        case .system:
            window.appearance = nil
        }
    }
}