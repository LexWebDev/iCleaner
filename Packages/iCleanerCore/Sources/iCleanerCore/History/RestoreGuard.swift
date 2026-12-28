import Foundation

/// The journal is an ordinary file that anyone can edit. So a file may come only from the Trash
/// or the holding folder, and may go only to a place iCleaner takes files from.
public struct RestoreGuard: Sendable {
    private static let applePrefix = "com.apple."

    private let locations: SearchLocations
    private let applicationFolders: [URL]
    private let trashFolders: [URL]
    private let holdingFolder: URL

    public init(locations: SearchLocations, applicationFolders: [URL], trashFolders: [URL], holdingFolder: URL) {
        self.locations = locations
        self.applicationFolders = applicationFolders
        self.trashFolders = trashFolders
        self.holdingFolder = holdingFolder
    }

    func allows(_ item: MovedItem) -> Bool {
        guard let trashed = item.trashed, !Self.hasDotSegments(trashed), !Self.hasDotSegments(item.original) else {
            return false
        }

        return (isInTrash(trashed) || isHeld(trashed)) && isKnownPlace(item.original, trashed: trashed)
            && !isSystemService(item.original)
    }

    /// macOS runs these files with administrator rights, and nothing in the journal can prove where they came from.
    private func isSystemService(_ url: URL) -> Bool {
        locations.systemServiceFolders.contains { !Self.names(of: url, below: $0).isEmpty }
    }

    func isHeld(_ url: URL) -> Bool {
        let batch = url.deletingLastPathComponent()

        return Self.realPath(of: batch.deletingLastPathComponent()) == Self.realPath(of: holdingFolder)
            && !FolderInspector.isSymbolicLink(URL(filePath: Self.path(of: batch)))
    }

    private func isInTrash(_ url: URL) -> Bool {
        let folder = Self.realPath(of: url.deletingLastPathComponent())

        return trashFolders.contains { Self.realPath(of: $0) == folder }
    }

    private func isKnownPlace(_ url: URL, trashed: URL) -> Bool {
        isUpdaterFolder(url) || isInsideLibrary(url, trashed: trashed) || isApplication(url) || isDotPath(url)
    }

    private func isInsideLibrary(_ url: URL, trashed: URL) -> Bool {
        let path = Self.path(of: url)
        guard !locations.all.contains(where: { Self.path(of: $0.url).lowercased() == path.lowercased() }) else {
            return false
        }

        let containing = locations.all.filter { path.hasPrefix(Self.path(of: $0.url) + "/") }
        guard let closest = containing.max(by: { Self.path(of: $0.url).count < Self.path(of: $1.url).count }),
            let key = Self.key(of: url, trashed: trashed, in: closest)
        else { return false }

        return !key.identifier.hasPrefix(Self.applePrefix) && !SystemFolderNames.contains(key.name)
            && !FolderInspector.leadsThroughLink(url, below: closest.url)
    }

    private static func key(of url: URL, trashed: URL, in location: SearchLocation) -> ItemKey? {
        let names = names(of: url, below: location.url)
        guard let folderName = names.first else { return nil }
        guard location.kind == .containers, UUID(uuidString: folderName) != nil else {
            return ItemKey(fileName: folderName)
        }

        let container = names.count == 1 ? trashed : location.url.appending(path: folderName)

        return FolderInspector.containerIdentifier(of: container).map(ItemKey.init(fileName:))
    }

    private func isUpdaterFolder(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        let isKnown = locations.updaterFolders(named: name).contains { Self.path(of: $0) == Self.path(of: url) }

        return name.hasSuffix("-updater") && isKnown
            && !FolderInspector.leadsThroughLink(url, below: locations.homeLibrary)
    }

    /// Caches keep nothing that could be blocked by a new folder, unlike the data of an app.
    func needsItsFolder(_ url: URL) -> Bool {
        let path = Self.path(of: url)
        let closest = locations.all.filter { path.hasPrefix(Self.path(of: $0.url) + "/") }
            .max { Self.path(of: $0.url).count < Self.path(of: $1.url).count }

        return closest?.kind.category == .data
    }

    /// The same depth as in the list of apps: the folder itself and one level below.
    private func isApplication(_ url: URL) -> Bool {
        guard url.pathExtension.lowercased() == "app" else { return false }

        return applicationFolders.contains { folder in
            (1...2).contains(Self.names(of: url, below: folder).count)
                && !FolderInspector.leadsThroughLink(url, below: folder)
        }
    }

    private func isDotPath(_ url: URL) -> Bool {
        let fileName = url.lastPathComponent
        let name = fileName.hasPrefix(".") ? String(fileName.dropFirst()) : fileName
        let parent = URL(filePath: Self.path(of: url.deletingLastPathComponent()))

        return locations.exactPaths(for: [name]).contains { Self.path(of: $0) == Self.path(of: url) }
            && !FolderInspector.isSymbolicLink(parent)
    }

    private static func names(of url: URL, below folder: URL) -> [String] {
        let prefix = path(of: folder) + "/"
        let path = path(of: url)
        guard path.hasPrefix(prefix) else { return [] }

        return path.dropFirst(prefix.count).split(separator: "/").map(String.init)
    }

    private static func hasDotSegments(_ url: URL) -> Bool {
        url.path(percentEncoded: false).split(separator: "/").contains { $0 == ".." || $0 == "." }
    }

    private static func path(of url: URL) -> String {
        url.path(percentEncoded: false).withoutTrailingSlash
    }

    private static func realPath(of url: URL) -> String {
        path(of: url.resolvingSymlinksInPath())
    }
}
