import Foundation

public struct InstalledApps: Sendable {
    public let listed: [AppIdentity]
    public let all: [AppIdentity]
    public let chromeWebApps: [URL]

    public init(listed: [AppIdentity], all: [AppIdentity], chromeWebApps: [URL] = []) {
        self.listed = listed
        self.all = all
        self.chromeWebApps = chromeWebApps
    }
}

public struct AppCatalog: Sendable {
    static let chromeWebAppPrefix = "com.google.Chrome.app."
    private static let hiddenIdentifiers: Set<String> = ["com.apple.Safari"]
    private static let ignoredFolderNames: Set<String> = [".Trash", "DerivedData"]

    private let roots: [URL]
    private let systemRoots: [URL]
    private let excludedRoots: [URL]
    private let reader: AppIdentityReader
    private let finder: any AppFinding
    private let ownIdentifier: String

    public init(
        roots: [URL],
        systemRoots: [URL],
        excludedRoots: [URL],
        reader: AppIdentityReader,
        finder: any AppFinding,
        ownIdentifier: String
    ) {
        self.roots = roots
        self.systemRoots = systemRoots
        self.excludedRoots = excludedRoots
        self.reader = reader
        self.finder = finder
        self.ownIdentifier = ownIdentifier
    }

    public func load() async -> InstalledApps {
        async let foundURLs = finder.appURLs()

        let appURLs = roots.flatMap(appsOneFolderDeep)
        let listedURLs = appURLs.filter { !FolderInspector.isSymbolicLink($0) }
        let linkedURLs = appURLs.filter(FolderInspector.isSymbolicLink).map { $0.resolvingSymlinksInPath() }
        let listedPaths = Set(listedURLs.map(canonicalPath))
        let systemURLs = systemRoots.flatMap(appsOneFolderDeep)
        let foundInstallations = await foundURLs.filter(isInstallation)
        let otherURLs = uniqueURLs(linkedURLs + foundInstallations).filter { !listedPaths.contains(canonicalPath($0)) }

        async let listedIdentities = readAll(listedURLs)
        async let otherIdentities = readAll(systemURLs + otherURLs)
        let visible = await listedIdentities
        let known = (visible + (await otherIdentities)).sorted { $0.bundleURL.path < $1.bundleURL.path }

        return InstalledApps(
            listed: visible.filter(isListed).sorted(by: isOrderedBefore),
            all: known.filter { !isChromeWebApp($0) },
            chromeWebApps: known.filter(isChromeWebApp).map(\.bundleURL)
        )
    }

    private func appsOneFolderDeep(in root: URL) -> [URL] {
        contents(of: root).flatMap { item in
            isApp(item) ? [item] : contents(of: item).filter(isApp)
        }
    }

    private func uniqueURLs(_ urls: [URL]) -> [URL] {
        var seenPaths: Set<String> = []

        return urls.filter { seenPaths.insert(canonicalPath($0)).inserted }
    }

    private func contents(of folder: URL) -> [URL] {
        let items = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        )

        return items ?? []
    }

    private func readAll(_ urls: [URL]) async -> [AppIdentity] {
        await withTaskGroup(of: AppIdentity?.self) { group in
            for url in urls {
                group.addTask { reader.read(url) }
            }

            var identities: [AppIdentity] = []
            for await case let identity? in group {
                identities.append(identity)
            }

            return identities
        }
    }

    private func isInstallation(_ url: URL) -> Bool {
        let path = canonicalPath(url)
        let isExcluded = excludedRoots.contains { path.hasPrefix(canonicalPath($0) + "/") }
        let parentNames = url.deletingLastPathComponent().pathComponents
        let isInsideAnotherBundle = parentNames.contains { $0.hasSuffix(".app") }
        let isIgnored = parentNames.contains { Self.ignoredFolderNames.contains($0) }

        return !isExcluded && !isInsideAnotherBundle && !isIgnored
    }

    private func isListed(_ app: AppIdentity) -> Bool {
        app.bundleIdentifier != ownIdentifier
            && !Self.hiddenIdentifiers.contains(app.bundleIdentifier)
            && !isChromeWebApp(app)
    }

    private func isChromeWebApp(_ app: AppIdentity) -> Bool {
        app.bundleIdentifier.hasPrefix(Self.chromeWebAppPrefix)
    }

    private func isApp(_ url: URL) -> Bool {
        url.pathExtension.lowercased() == "app"
    }

    private func canonicalPath(_ url: URL) -> String {
        url.resolvingSymlinksInPath().path(percentEncoded: false).trimmingSuffix("/")
    }

    private func isOrderedBefore(_ left: AppIdentity, _ right: AppIdentity) -> Bool {
        left.displayName.localizedStandardCompare(right.displayName) == .orderedAscending
    }
}

extension String {
    fileprivate func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}
