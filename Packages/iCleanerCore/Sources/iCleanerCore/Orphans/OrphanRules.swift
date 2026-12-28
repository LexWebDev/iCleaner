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
    private static let genericNames: Set<String> = [
        "app", "application", "browser", "client", "desktop", "helper", "installer", "mac", "macos", "main", "osx",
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
        let parts = key.identifier.split(separator: ".").map(String.init)
        guard parts.count >= Self.partCount, Self.isDomain(parts[0]), !key.name.contains(Self.appleMark),
            !SharedComponents.contain(key.identifier), !isOwned(key)
        else { return nil }

        let isRelative = companies.contains("\(parts[0]).\(parts[1]).")

        return OrphanTrace(
            identifier: parts.prefix(Self.partCount).joined(separator: "."),
            name: Self.displayName(parts, in: fileName), certainty: isRelative ? .possible : .certain)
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

    private static func isDomain(_ part: String) -> Bool {
        part.count == 2 || domains.contains(part)
    }

    private static func plain(_ name: String) -> String {
        name.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static func displayName(_ parts: [String], in fileName: String) -> String {
        let word = genericNames.contains(parts[2]) ? parts[1] : parts[2]
        let original = fileName.range(of: word, options: [.caseInsensitive, .backwards]).map { fileName[$0] }
        let name = original.map(String.init) ?? word

        return name == word ? word.prefix(1).uppercased() + word.dropFirst() : name
    }
}
