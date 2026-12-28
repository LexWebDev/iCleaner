import Foundation

public enum LocationKind: Sendable {
    case applicationSupport
    case caches
    case logs
    case crashReports
    case containers
    case groupContainers
    case launchAgents
    case launchDaemons
    case homeDotfiles
    case other

    var category: FileCategory {
        switch self {
        case .caches: .cache
        case .logs, .crashReports: .logs
        default: .data
        }
    }
}

public struct SearchLocation: Sendable {
    public let url: URL
    public let kind: LocationKind
}

/// The only folders iCleaner looks into. Personal folders are not here on purpose.
public struct SearchLocations: Sendable {
    static let minimumNameLength = 3
    private static let protectedDotNames: Set<String> = ["config", "ssh", "gnupg", "trash", "local", "cache"]

    public let all: [SearchLocation]
    private let home: URL
    let homeLibrary: URL
    let localLibrary: URL
    let personal: [SearchLocation]
    let systemServiceFolders: [URL]

    public init(home: URL, localLibrary: URL) {
        self.home = home
        self.localLibrary = localLibrary
        systemServiceFolders = ["LaunchAgents", "LaunchDaemons", "PrivilegedHelperTools"]
            .map { localLibrary.appending(path: $0) }

        let userFolders: [(String, LocationKind)] = [
            ("Application Support", .applicationSupport),
            ("Application Support/CrashReporter", .crashReports),
            ("Caches", .caches),
            ("Preferences", .other),
            ("Preferences/ByHost", .other),
            ("Containers", .containers),
            ("Group Containers", .groupContainers),
            ("Application Scripts", .other),
            ("HTTPStorages", .other),
            ("WebKit", .other),
            ("Cookies", .other),
            ("Logs", .logs),
            ("Saved Application State", .other),
            ("LaunchAgents", .launchAgents),
        ]
        let localFolders: [(String, LocationKind)] = [
            ("Application Support", .applicationSupport),
            ("Caches", .caches),
            ("Preferences", .other),
            ("Logs", .logs),
            ("LaunchAgents", .launchAgents),
            ("LaunchDaemons", .launchDaemons),
            ("PrivilegedHelperTools", .other),
        ]

        let homeLibrary = home.appending(path: "Library")
        self.homeLibrary = homeLibrary
        let userLocations = userFolders.map { SearchLocation(url: homeLibrary.appending(path: $0.0), kind: $0.1) }
        let localLocations = localFolders.map { SearchLocation(url: localLibrary.appending(path: $0.0), kind: $0.1) }
        personal = userLocations
        all = userLocations + localLocations
    }

    var personalAgents: URL { homeLibrary.appending(path: "LaunchAgents") }
    var nestedUpdaters: URL { homeLibrary.appending(path: "Application Support/Caches") }

    func exactPaths(of app: AppIdentity) -> [URL] {
        exactPaths(for: app.names + [IdentifierName.name(of: app)].compactMap(\.self))
    }

    public func exactPaths(for names: [String]) -> [URL] {
        let candidates = names.flatMap { [$0.lowercased(), $0] }
        var paths: [URL] = []

        for name in candidates where isUsableDotName(name) {
            let locations = [home.appending(path: ".\(name)"), home.appending(path: ".config/\(name)")]
            paths += locations.filter { !paths.contains($0) }
        }

        return paths
    }

    public func updaterFolders(named name: String) -> [URL] {
        ["Caches", "Application Support/Caches"].map { home.appending(path: "Library/\($0)/\(name)") }
    }

    /// Firefox and its relatives repeat the whole path of the app here: `updates/Applications/Firefox`.
    func mozillaUpdates(of app: AppIdentity) -> URL {
        let appPath = app.bundleURL.deletingPathExtension().path(percentEncoded: false)

        return homeLibrary.appending(path: "Caches/Mozilla/updates").appending(path: String(appPath.dropFirst()))
    }

    private func isUsableDotName(_ name: String) -> Bool {
        name.count >= Self.minimumNameLength
            && !name.contains("/")
            && !name.hasPrefix(".")
            && !Self.protectedDotNames.contains(name.lowercased())
    }
}
