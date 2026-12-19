import AppKit

@MainActor
private func runApplication() {
    let application = NSApplication.shared
    let applicationDelegate = AppDelegate()
    application.delegate = applicationDelegate
    application.run()
}

MainActor.assumeIsolated {
    runApplication()
}
