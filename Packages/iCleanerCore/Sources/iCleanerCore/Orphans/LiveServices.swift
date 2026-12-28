import Foundation

/// Background services work without an app in `/Applications`, so their files are not leftovers.
enum LiveServices {
    static func identifiers(in folders: [URL]) -> [String] {
        folders.flatMap(contents).map { ItemKey(fileName: $0.lastPathComponent).identifier }
    }

    /// An agent that starts a missing program is a leftover. If that cannot be found out, it is alive.
    static func isAlive(_ agent: URL) -> Bool {
        guard let data = try? Data(contentsOf: agent),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
            let values = plist as? [String: Any],
            let program = values["Program"] as? String ?? (values["ProgramArguments"] as? [String])?.first,
            program.hasPrefix("/")
        else { return true }

        return FolderInspector.presence(of: URL(filePath: program)) != .missing
    }

    private static func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    }
}
