import Foundation

public struct AppIdentityReader: Sendable {
    private static let nestedBundleExtensions: Set<String> = ["app", "appex", "xpc"]
    private static let sharedFrameworkPrefixes = ["org.sparkle-project."]
    private static let maximumNestedDepth = 7
    private static let updaterFolderKey = "updaterCacheDirName:"
    private static let updaterFolderEnding = "-updater"

    private let signatures: any SignatureReading

    public init(signatures: any SignatureReading) {
        self.signatures = signatures
    }

    public func read(_ bundleURL: URL) -> AppIdentity? {
        guard let info = infoPlist(of: bundleURL),
            let bundleIdentifier = info["CFBundleIdentifier"] as? String,
            !bundleIdentifier.isEmpty
        else {
            return nil
        }

        let signature = signatures.signature(of: bundleURL)

        return AppIdentity(
            bundleURL: bundleURL,
            bundleIdentifier: bundleIdentifier,
            names: names(of: bundleURL, info: info),
            nestedIdentifiers: nestedIdentifiers(in: bundleURL),
            applicationGroups: signature?.applicationGroups ?? [],
            teamIdentifier: signature?.teamIdentifier,
            version: info["CFBundleShortVersionString"] as? String,
            updaterFolderName: updaterFolderName(in: bundleURL)
        )
    }

    private func infoPlist(of bundleURL: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: bundleURL.appending(path: "Contents/Info.plist")) else { return nil }

        let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)

        return plist as? [String: Any]
    }

    private func names(of bundleURL: URL, info: [String: Any]) -> [String] {
        let candidates = [
            bundleURL.deletingPathExtension().lastPathComponent,
            info["CFBundleDisplayName"] as? String,
            info["CFBundleName"] as? String,
        ]

        var names: [String] = []
        for case let candidate? in candidates where !candidate.isEmpty && !names.contains(candidate) {
            names.append(candidate)
        }

        return names
    }

    private func nestedIdentifiers(in bundleURL: URL) -> Set<String> {
        let contents = bundleURL.appending(path: "Contents")
        let enumerator = FileManager.default.enumerator(at: contents, includingPropertiesForKeys: nil)
        var identifiers: Set<String> = []

        while let item = enumerator?.nextObject() as? URL {
            if let level = enumerator?.level, level >= Self.maximumNestedDepth {
                enumerator?.skipDescendants()
            }

            guard Self.nestedBundleExtensions.contains(item.pathExtension.lowercased()) else { continue }

            if let identifier = infoPlist(of: item)?["CFBundleIdentifier"] as? String, isOwn(identifier) {
                identifiers.insert(identifier)
            }
        }

        return identifiers
    }

    /// Electron apps keep this note for their updater. The name comes from outside, so only
    /// a plain folder name with the usual ending is accepted.
    private func updaterFolderName(in bundleURL: URL) -> String? {
        let note = bundleURL.appending(path: "Contents/Resources/app-update.yml")
        guard let text = try? String(contentsOf: note, encoding: .utf8) else { return nil }

        let name = text.split(whereSeparator: \.isNewline)
            .first { $0.hasPrefix(Self.updaterFolderKey) }?
            .dropFirst(Self.updaterFolderKey.count)
            .trimmingCharacters(in: CharacterSet(charactersIn: " '\""))
        guard let name, name.hasSuffix(Self.updaterFolderEnding), name.count > Self.updaterFolderEnding.count,
            !name.hasPrefix("."), !name.contains("/")
        else { return nil }

        return name
    }

    private func isOwn(_ identifier: String) -> Bool {
        !identifier.isEmpty && !Self.sharedFrameworkPrefixes.contains { identifier.hasPrefix($0) }
    }
}
