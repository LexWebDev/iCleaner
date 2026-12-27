import Foundation

public protocol AppFinding: Sendable {
    func appURLs() async -> [URL]
}

public struct SpotlightAppFinder: AppFinding {
    public init() {}

    public func appURLs() async -> [URL] {
        await Task.detached(priority: .userInitiated) { Self.runQuery() }.value
    }

    private static func runQuery() -> [URL] {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/mdfind")
        process.arguments = ["kMDItemContentType == 'com.apple.application-bundle'"]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        guard (try? process.run()) != nil else { return [] }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        return (String(bytes: data, encoding: .utf8) ?? "")
            .split(separator: "\n")
            .map { URL(filePath: String($0)) }
    }
}
