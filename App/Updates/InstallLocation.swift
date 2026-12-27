import Foundation

enum InstallLocation {
    static func isInstalled(_ bundleURL: URL, home: URL) -> Bool {
        let folders = [URL(filePath: "/Applications"), home.appending(path: "Applications")]
        let components = bundleURL.standardizedFileURL.pathComponents

        return folders.contains { components.starts(with: $0.standardizedFileURL.pathComponents) }
    }
}
