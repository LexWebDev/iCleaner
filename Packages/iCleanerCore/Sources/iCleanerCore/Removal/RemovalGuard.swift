import Foundation

/// The last check before a file is moved: is it really one of the places iCleaner may touch?
/// It does not trust the scanner and looks at the real path, with links in parent folders resolved.
public struct RemovalGuard: Sendable {
    private static let vendorFolderKinds: Set<LocationKind> = [.applicationSupport, .caches, .logs]

    private let locations: [SearchLocation]
    private let exactPaths: Set<String>
    private let vendor: VendorNames
    private let appNames: Set<String>

    public init(locations: SearchLocations, target: AppIdentity, webApps: [URL]) {
        self.locations = locations.all
        vendor = VendorNames(app: target)
        appNames = Set(target.names.map(ItemKey.normalize))

        let updaterFolders = target.updaterFolderName.map(locations.updaterFolders) ?? []
        let single =
            [target.bundleURL] + webApps + locations.exactPaths(of: target) + updaterFolders
            + [locations.mozillaUpdates(of: target)]
        exactPaths = Set(single.map(Self.path(of:)))
    }

    public func check(_ url: URL) throws(TrashError) {
        guard url.isFileURL, !Self.hasDotSegments(url), isAllowed(url), !leadsThroughLink(url) else {
            throw .outsideAllowedFolders
        }
    }

    public func check(_ part: AppPart) throws(TrashError) {
        guard part.category.isCleanable, part.leftover.certainty == .certain,
            part.leftover.reason != .application
        else { throw .outsideAllowedFolders }
        try check(part.leftover.url)

        guard part.isNested else { return }
        guard !Self.hasDotSegments(part.url), liesInside(part) else { throw .outsideAllowedFolders }
    }

    private func liesInside(_ part: AppPart) -> Bool {
        let folder = Self.path(of: part.leftover.url)
        let path = Self.path(of: part.url)
        guard path.hasPrefix(folder + "/"), !FolderInspector.isSymbolicLink(part.leftover.url),
            !FolderInspector.isSymbolicLink(URL(filePath: path)),
            let realRoot = FileIdentity.realFolder(of: part.leftover.url),
            let realFolder = FileIdentity.realFolder(of: URL(filePath: path))
        else { return false }

        let middle = Self.parent(of: path).dropFirst(Self.parent(of: folder).count)

        return realFolder == realRoot + middle
    }

    func kind(of url: URL) -> LocationKind? {
        location(at: Self.parent(of: Self.path(of: url)))?.kind
    }

    private func isAllowed(_ url: URL) -> Bool {
        let path = Self.path(of: url)
        guard location(at: path) == nil else { return false }
        guard !exactPaths.contains(path) else { return true }

        let parent = Self.parent(of: path)
        if location(at: parent) != nil {
            let name = ItemKey(fileName: url.lastPathComponent).name
            guard !SystemFolderNames.contains(name) else { return false }
            let isOwnFolder = appNames.contains(name)

            return isOwnFolder || !isVendorFolder(path)
        }

        return isVendorFolder(parent)
    }

    private func isVendorFolder(_ path: String) -> Bool {
        guard let location = location(at: Self.parent(of: path)), Self.vendorFolderKinds.contains(location.kind) else {
            return false
        }

        return ItemKey(fileName: URL(filePath: path).lastPathComponent).name == vendor.vendor
    }

    private func location(at path: String) -> SearchLocation? {
        locations.first { Self.path(of: $0.url) == path }
    }

    /// Links above the search folders (`/var` → `/private/var`) are fine, links below them are not.
    private func leadsThroughLink(_ url: URL) -> Bool {
        let parent = Self.parent(of: Self.path(of: url))
        var foldersToCheck = [parent]

        while let folder = foldersToCheck.last, location(at: folder) == nil {
            guard folder.count > 1 else { return FolderInspector.isSymbolicLink(URL(filePath: parent)) }
            foldersToCheck.append(Self.parent(of: folder))
        }

        return foldersToCheck.contains { FolderInspector.isSymbolicLink(URL(filePath: $0)) }
    }

    private static func hasDotSegments(_ url: URL) -> Bool {
        url.path(percentEncoded: false).split(separator: "/").contains { $0 == ".." || $0 == "." }
    }

    private static func path(of url: URL) -> String {
        let path = url.path(percentEncoded: false)

        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private static func parent(of path: String) -> String {
        (path as NSString).deletingLastPathComponent
    }
}
