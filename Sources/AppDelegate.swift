import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let state = AppState()

    private var window: NSWindow!
    private var statusItem: NSStatusItem!
    private var statusMenu: NSMenu!
    private var startStopItem: NSMenuItem!
    private var pauseResumeItem: NSMenuItem!
    private var openItem: NSMenuItem!
    private var quitItem: NSMenuItem!
    private var phaseCancellable: AnyCancellable?
    private var languageCancellable: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildMainWindow()
        buildStatusItem()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(showWindow),
            name: .showMouseDotterWindow,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(hideWindow),
            name: .hideMouseDotterWindow,
            object: nil
        )

        phaseCancellable = state.$phase
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusIcon() }
        languageCancellable = state.$settings
            .map(\.language)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusIcon() }

        state.refreshAccessibility()
        fputs("MouseDotter launched; accessibilityTrusted=\(state.accessibilityTrusted)\n", stderr)
        showWindow()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        state.refreshAccessibility()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    // MARK: - Window

    private func buildMainWindow() {
        let root = ContentView(state: state)
        let host = NSHostingController(rootView: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Mouse Dotter"
        window.contentViewController = host
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 500, height: 560)
        window.setFrameAutosaveName("MouseDotterMainWindow")
        window.center()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showWindow() {
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        state.refreshAccessibility()
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func hideWindow() {
        window.orderOut(nil)
    }

    // MARK: - Status item

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.title = "○"
            button.font = NSFont.systemFont(ofSize: 17, weight: .bold)
            button.toolTip = "Mouse Dotter"
            button.setAccessibilityLabel("Mouse Dotter")
        }

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self

        openItem = NSMenuItem(title: state.text("Open Mouse Dotter"), action: #selector(showWindow), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)
        menu.addItem(.separator())

        startStopItem = NSMenuItem(title: state.text("Start"), action: #selector(toggleRun), keyEquivalent: "")
        startStopItem.target = self
        menu.addItem(startStopItem)

        pauseResumeItem = NSMenuItem(title: state.text("Pause"), action: #selector(togglePause), keyEquivalent: "")
        pauseResumeItem.target = self
        menu.addItem(pauseResumeItem)

        menu.addItem(.separator())
        quitItem = NSMenuItem(title: state.text("Quit Mouse Dotter"), action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
        statusMenu = menu
        updateStatusIcon()
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        button.title = state.phase == .idle ? "○" : "●"
        button.toolTip = state.text(state.phase == .idle ? "Mouse Dotter is idle" : "Mouse Dotter is running")
        openItem?.title = state.text("Open Mouse Dotter")
        startStopItem?.title = state.text(state.phase == .idle ? "Start" : "Stop")
        pauseResumeItem?.isEnabled = state.phase.isActive
        pauseResumeItem?.title = state.text(state.phase == .running ? "Pause" : "Resume")
        quitItem?.title = state.text("Quit Mouse Dotter")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        updateStatusIcon()
    }

    @objc private func toggleRun() {
        if state.phase == .idle {
            state.start()
        } else {
            state.stop()
        }
    }

    @objc private func togglePause() {
        state.togglePause()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
