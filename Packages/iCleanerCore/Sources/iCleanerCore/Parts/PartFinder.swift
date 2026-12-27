import Foundation

public struct PartFinder: Sendable {
    private static let maximumDepth = 6
    private static let browserCacheNames: Set<String> = [
        "Code Cache", "GPUCache", "GrShaderCache", "GraphiteDawnCache", "DawnCache", "DawnGraphiteCache",
        "DawnWebGPUCache",
    ]
    /// Ordinary words: TablePlus, for one, keeps saved queries in `Cache`. These need a proof.
    private static let ambiguousCacheNames: Set<String> = [
        "Cache", "CachedData", "CachedExtensionVSIXs", "ShaderCache",
    ]
    private static let browserNeighbours = browserCacheNames.union(["Local Storage", "Session Storage"])
    private static let browserCacheContents: Set<String> = ["Cache_Data", "index-dir", "data_0"]

    private static let systemCachePaths = [["Library", "Caches"], ["Data", "Library", "Caches"]]
    private static let logPaths = [["logs"], ["Library", "Logs"], ["Data", "Library", "Logs"]]
    private static let programFolderNames: Set<String> = ["steamapps", "node_modules"]
    private static let programExtensions: Set<String> = [
        "app", "appex", "bundle", "kext", "plugin", "xpc",
    ]
    private static let personalNames: Set<String> = [
        "Documents", "Desktop", "Downloads", "Movies", "Music", "Pictures",
    ]

    private let mediaRules: [MediaRule]

    public init(mediaRules: [MediaRule] = MediaRule.verified) {
        self.mediaRules = mediaRules
    }

    @concurrent
    public func nestedParts(of leftover: Leftover) async -> [AppPart] {
        guard leftover.certainty == .certain, leftover.category == .data,
            !FolderInspector.isSymbolicLink(leftover.url)
        else { return [] }

        var parts: [AppPart] = []
        search(leftover.url, path: [], in: leftover, found: &parts)

        return parts
    }

    private func search(_ folder: URL, path: [String], in leftover: Leftover, found parts: inout [AppPart]) {
        guard path.count < Self.maximumDepth, !Task.isCancelled else { return }

        let names = Self.subfolders(of: folder)
        let isBrowserFolder = !Self.browserNeighbours.isDisjoint(with: names)

        for name in names where !Self.personalNames.contains(name) {
            let child = folder.appending(path: name, directoryHint: .isDirectory)
            guard !Self.isProgram(child) else { continue }
            let childPath = path + [name]

            if Self.systemCachePaths.contains(childPath) {
                parts += Self.contents(of: child).map { AppPart(url: $0, category: .cache, leftover: leftover) }
            } else if Self.isBrowserCache(child, named: name, inBrowserFolder: isBrowserFolder) {
                parts.append(AppPart(url: child, category: .cache, leftover: leftover))
            } else if let category = category(of: childPath, in: leftover) {
                parts.append(AppPart(url: child, category: category, leftover: leftover))
            } else {
                search(child, path: childPath, in: leftover, found: &parts)
            }
        }
    }

    private func category(of path: [String], in leftover: Leftover) -> FileCategory? {
        if Self.logPaths.contains(path) { return .logs }

        return mediaRules.contains { $0.matches(path, in: leftover) } ? .media : nil
    }

    private static func isProgram(_ folder: URL) -> Bool {
        if programFolderNames.contains(folder.lastPathComponent) || folder.pathExtension == "framework" { return true }

        return programExtensions.contains(folder.pathExtension.lowercased())
            && FolderInspector.presence(of: folder.appending(path: "Contents")) != .missing
    }

    private static func isBrowserCache(_ folder: URL, named name: String, inBrowserFolder: Bool) -> Bool {
        if browserCacheNames.contains(name) { return true }
        guard ambiguousCacheNames.contains(name) else { return false }

        return inBrowserFolder
            || browserCacheContents.contains { item in
                FolderInspector.presence(of: folder.appending(path: item)) != .missing
            }
    }

    private static func contents(of folder: URL) -> [URL] {
        let items = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)

        return (items ?? []).filter { !FolderInspector.isSymbolicLink($0) }
    }

    private static func subfolders(of folder: URL) -> [String] {
        guard let directory = opendir(folder.path(percentEncoded: false)) else { return [] }
        defer { closedir(directory) }
        var names: [String] = []

        while let entry = readdir(directory) {
            guard entry.pointee.d_type == DT_DIR else { continue }
            let name = withUnsafePointer(to: &entry.pointee.d_name) { pointer in
                pointer.withMemoryRebound(to: CChar.self, capacity: Int(entry.pointee.d_namlen) + 1) {
                    String(cString: $0)
                }
            }

            if name != "." && name != ".." {
                names.append(name)
            }
        }

        return names.sorted()
    }
}
