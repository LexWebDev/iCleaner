import Foundation

struct OrphanTrace: Sendable, Equatable {
    let identifier: String
    let name: String
    let certainty: Certainty
}

/// Decides that nobody owns a file. Any doubt means "somebody does".
struct OrphanRules: Sendable {
    private static let domains: Set<String> = [
        "app", "biz", "com", "company", "design", "dev", "info", "net", "org", "pro", "software", "studio", "tech",
        "tools", "trade", "xyz",
    ]
    /// These say nothing about the app, so the company stands for it: `com.spotify.client` is Spotify.
    private static let genericNames: Set<String> = [
        "app", "application", "browser", "chat", "client", "desktop", "helper", "installer", "launcher", "mac",
        "macos", "main", "osx", "shared", "shared-cache", "widget", "widgets",
    ]
    private static let appleMark = "com.apple"
    private static let partCount = 3

    private let apps: [ComparableIdentity]
    private let companies: Set<String>
    private let claimedNames: Set<String>
    private let updaterFolders: Set<String>

    init(installed: InstalledApps) {
        apps = installed.all.map(ComparableIdentity.init)
        companies = Set(apps.compactMap(\.vendor.identifierPrefix))
        updaterFolders = Set(installed.all.compactMap { $0.updaterFolderName?.lowercased() })

        let words = apps.flatMap { app in
            Array(app.names) + [app.vendor.vendor, app.identifierName].compactMap(\.self)
        }
        claimedNames = Set(words.map(Self.plain).filter { $0.count >= SearchLocations.minimumNameLength })
    }

    func trace(of key: ItemKey, fileName: String) -> OrphanTrace? {
        let parts = Self.parts(of: key)
        guard Self.isIdentifier(key), !key.name.contains(Self.appleMark),
            !SharedComponents.contain(key.identifier), !isOwned(key)
        else { return nil }

        let isRelative = companies.contains("\(parts[0]).\(parts[1]).")

        let isNamed = parts[2].count >= SearchLocations.minimumNameLength && !Self.genericNames.contains(parts[2])
        let known = parts.prefix(isNamed ? Self.partCount : Self.partCount - 1)

        return OrphanTrace(
            identifier: known.joined(separator: "."), name: Self.displayName(known.last ?? "", in: fileName),
            certainty: isRelative ? .possible : .certain)
    }

    /// Apps name folders loosely: `remove.bg` keeps its data in `remove.bg-desktop`.
    func isClaimed(folderNamed name: String) -> Bool {
        let folder = Self.plain(name)

        return claimedNames.contains { folder.hasPrefix($0) || $0.hasPrefix(folder) }
    }

    func isClaimed(updaterFolder name: String) -> Bool {
        updaterFolders.contains(name.lowercased())
            || isClaimed(folderNamed: String(name.dropLast(EngineFolder.updaterSuffix.count)))
    }

    private func isOwned(_ key: ItemKey) -> Bool {
        apps.contains { app in
            app.mainIdentifier.owns(key.identifier) || app.hasComponent(key) || app.declaresGroup(key)
                || app.names.contains(key.name)
        }
    }

    /// `com.company.app`, unlike `warp.log.old`.
    static func isIdentifier(_ key: ItemKey) -> Bool {
        let parts = parts(of: key)

        return parts.count >= partCount && (parts[0].count == 2 || domains.contains(parts[0]))
    }

    private static func parts(of key: ItemKey) -> [String] {
        key.identifier.split(separator: ".").map(String.init)
    }

    private static func plain(_ name: String) -> String {
        name.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static func displayName(_ word: String, in fileName: String) -> String {
        let original = fileName.range(of: word, options: [.caseInsensitive, .backwards]).map { fileName[$0] }
        let name = original.map(String.init) ?? word

        return name == word ? word.prefix(1).uppercased() + word.dropFirst() : name
    }
}
