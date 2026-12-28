import AppKit

/// Apps macOS knows about, wherever they are: on another disk, in an open disk image, already running.
public protocol AppRegistry: Sendable {
    func knows(_ identifier: String) async -> Bool
    func programs() async -> [URL]
}

public struct SystemAppRegistry: AppRegistry {
    private let finder: any AppFinding

    public init(finder: any AppFinding = SpotlightAppFinder()) {
        self.finder = finder
    }

    @MainActor
    public func knows(_ identifier: String) async -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) != nil
            || NSWorkspace.shared.runningApplications.contains { Self.isSame($0.bundleIdentifier, identifier) }
    }

    @MainActor
    public func programs() async -> [URL] {
        await finder.appURLs() + NSWorkspace.shared.runningApplications.compactMap(\.bundleURL)
    }

    nonisolated static func isSame(_ running: String?, _ identifier: String) -> Bool {
        running?.lowercased() == identifier.lowercased()
    }
}
