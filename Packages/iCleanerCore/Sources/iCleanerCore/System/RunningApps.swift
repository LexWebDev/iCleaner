import AppKit

public protocol RunningApps: Sendable {
    func isRunning(_ app: AppIdentity) async -> Bool
    func quit(_ app: AppIdentity, timeout: Duration) async -> Bool
    func forceQuit(_ app: AppIdentity) async
}

@MainActor
public struct SystemRunningApps: RunningApps {
    private static let checkInterval = Duration.milliseconds(200)

    nonisolated public init() {}

    public func isRunning(_ app: AppIdentity) async -> Bool {
        !processes(of: app).isEmpty
    }

    public func quit(_ app: AppIdentity, timeout: Duration) async -> Bool {
        processes(of: app).forEach { $0.terminate() }

        return await waitUntilClosed(app, timeout: timeout)
    }

    public func forceQuit(_ app: AppIdentity) async {
        processes(of: app).forEach { $0.forceTerminate() }
        _ = await waitUntilClosed(app, timeout: .seconds(3))
    }

    private func waitUntilClosed(_ app: AppIdentity, timeout: Duration) async -> Bool {
        let deadline = ContinuousClock.now + timeout

        while !processes(of: app).isEmpty {
            guard ContinuousClock.now < deadline, !Task.isCancelled else { return false }
            try? await Task.sleep(for: Self.checkInterval)
        }

        return true
    }

    private func processes(of app: AppIdentity) -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { process in
            process.bundleURL.map { Self.isPart($0, of: app.bundleURL) } ?? false
        }
    }

    nonisolated static func isPart(_ process: URL, of app: URL) -> Bool {
        let processParts = process.resolvingSymlinksInPath().pathComponents
        let appParts = app.resolvingSymlinksInPath().pathComponents

        return processParts.starts(with: appParts)
    }
}
