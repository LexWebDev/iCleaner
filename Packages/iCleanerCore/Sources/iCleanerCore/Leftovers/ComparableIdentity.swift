import Foundation

struct IdentifierBase: Sendable {
    private let text: String
    private let longerPrefix: String
    private let partCount: Int

    init(_ identifier: String) {
        text = identifier.lowercased()
        longerPrefix = text + "."
        partCount = text.split(separator: ".").count
    }

    /// `com.figma.Desktop` owns `com.figma.Desktop.ShipIt`, but not `com.figma.DesktopBeta`.
    /// A short base such as `com.google` would claim files of many apps, so it only matches exactly.
    func owns(_ identifier: String) -> Bool {
        if identifier == text {
            return partCount >= 2
        }

        return partCount >= 3 && identifier.hasPrefix(longerPrefix)
    }
}

struct ComparableIdentity: Sendable {
    let app: AppIdentity
    let mainIdentifier: IdentifierBase
    let names: Set<String>
    let vendor: VendorNames
    private let nestedIdentifiers: [IdentifierBase]
    private let groups: Set<String>

    init(_ app: AppIdentity) {
        self.app = app
        mainIdentifier = IdentifierBase(app.bundleIdentifier)
        names = Set(app.names.map(ItemKey.normalize).filter { $0.count >= SearchLocations.minimumNameLength })
        vendor = VendorNames(app: app)
        nestedIdentifiers = app.nestedIdentifiers.map(IdentifierBase.init)
        groups = Set(app.applicationGroups.map { $0.lowercased() })
    }

    func hasComponent(_ key: ItemKey) -> Bool {
        nestedIdentifiers.contains { $0.owns(key.identifier) }
    }

    func declaresGroup(_ key: ItemKey) -> Bool {
        groups.contains(key.name)
    }
}
