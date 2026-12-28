import Foundation

/// Everything that programs still on this Mac may call their own. All texts are lowercased.
struct LivingClaims: Sendable {
    private(set) var identifiers: Set<String> = []
    private(set) var names: Set<String> = []
    private(set) var groups: Set<String> = []

    init(identifiers: [String] = [], names: [String] = [], groups: Set<String> = []) {
        self.identifiers = Set(identifiers.map { $0.lowercased() })
        self.names = Set(names.map(ItemKey.normalize))
        self.groups = Set(groups.map { $0.lowercased() })
    }

    init(_ app: AppIdentity) {
        self.init(
            identifiers: [app.bundleIdentifier] + app.nestedIdentifiers, names: app.names,
            groups: app.applicationGroups)
    }

    /// The first two words of every identifier: `com.figma`.
    var companies: Set<String> {
        Set(identifiers.compactMap { Self.prefixes(of: $0).first })
    }

    mutating func merge(_ other: LivingClaims) {
        identifiers.formUnion(other.identifiers)
        names.formUnion(other.names)
        groups.formUnion(other.groups)
    }

    /// Stricter than for a removal: `md.obsidian` owns `md.obsidian.ShipIt`. Extra caution only hides a leftover.
    func own(_ key: ItemKey) -> Bool {
        names.contains(key.name) || groups.contains(key.name)
            || !identifiers.isDisjoint(with: Self.prefixes(of: key.identifier))
    }

    func continues(_ identifier: String) -> Bool {
        identifiers.contains { $0 == identifier || $0.hasPrefix(identifier + ".") }
    }

    /// `com.maker.editor.mac` gives `com.maker`, `com.maker.editor` and itself.
    static func prefixes(of identifier: String) -> [String] {
        let parts = identifier.split(separator: ".")
        guard parts.count >= 2 else { return [] }

        return (2...parts.count).map { parts.prefix($0).joined(separator: ".") }
    }
}
