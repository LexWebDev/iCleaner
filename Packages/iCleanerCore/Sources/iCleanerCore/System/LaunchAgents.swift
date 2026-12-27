import Foundation

public protocol LaunchAgents: Sendable {
    func bootout(_ plist: URL) async
}

public struct SystemLaunchAgents: LaunchAgents {
    private let userID: uid_t
    private let runLaunchctl: @Sendable ([String]) async -> Void

    public init() {
        self.init(userID: getuid()) { _ = await CommandRunner.run("/bin/launchctl", $0) }
    }

    init(userID: uid_t, runLaunchctl: @escaping @Sendable ([String]) async -> Void) {
        self.userID = userID
        self.runLaunchctl = runLaunchctl
    }

    public func bootout(_ plist: URL) async {
        await runLaunchctl(["bootout", "gui/\(userID)", plist.path(percentEncoded: false)])
    }
}
