import Foundation
import iCleanerCore

enum TestApps {
    static let figma = app("Figma", id: "com.figma.Desktop")
    static let docker = app("Docker", id: "com.docker.docker")
    static let zed = app("Zed", id: "dev.zed.Zed")
    static let installed = InstalledApps(listed: [docker, figma, zed], all: [docker, figma, zed])

    static func app(_ name: String, id: String) -> AppIdentity {
        AppIdentity(bundleURL: URL(filePath: "/Applications/\(name).app"), bundleIdentifier: id, names: [name])
    }
}

func fixedSizes(_ sizes: [URL: Int64]) -> @Sendable ([URL]) -> AsyncStream<MeasuredSize> {
    { urls in
        AsyncStream { continuation in
            for url in urls {
                continuation.yield(MeasuredSize(url: url, bytes: sizes[url]))
            }
            continuation.finish()
        }
    }
}
