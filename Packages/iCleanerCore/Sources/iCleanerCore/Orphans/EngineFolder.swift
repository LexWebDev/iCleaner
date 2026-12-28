import Foundation

/// Apps built on a browser engine keep the same set of folders among their data. Command line tools do not.
enum EngineFolder {
    static let updaterSuffix = "-updater"

    private static let marks = [
        "Code Cache", "Crashpad", "GPUCache", "Local State", "Local Storage", "Session Storage",
    ]
    private static let requiredMarks = 2

    static func isData(_ folder: URL) -> Bool {
        guard !FolderInspector.isSymbolicLink(folder) else { return false }
        let found = marks.filter { FolderInspector.presence(of: folder.appending(path: $0)) != .missing }

        return found.count >= requiredMarks
    }
}
