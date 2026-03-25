import AppKit

@MainActor
enum AppActivation {
    static func ensureActive() {
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
