import AppKit

/// Apps macOS knows about, wherever they are: on another disk, in an open disk image, already running.
public protocol AppRegistry: Sendable {
    func knows(_ identifier: String) async -> Bool
}

struct SystemAppRegistry: AppRegistry {
    @MainActor
    func knows(_ identifier: String) async -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) != nil
            || !NSRunningApplication.runningApplications(withBundleIdentifier: identifier).isEmpty
    }
}
