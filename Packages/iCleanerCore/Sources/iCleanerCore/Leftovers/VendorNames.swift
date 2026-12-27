import Foundation

struct VendorNames: Sendable {
    private static let genericVendors: Set<String> = ["github", "gitlab", "electron"]

    let vendor: String?
    let identifierPrefix: String?
    private let names: [String]

    init(app: AppIdentity) {
        let parts = app.bundleIdentifier.lowercased().split(separator: ".").map(String.init)
        let isSpecific = parts.count >= 3 && !Self.genericVendors.contains(parts[1])

        vendor = isSpecific ? parts[1] : nil
        identifierPrefix = isSpecific ? "\(parts[0]).\(parts[1])." : nil
        names = app.names.map(ItemKey.normalize)
    }

    var namesInsideVendorFolder: Set<String> {
        guard let vendor else { return [] }

        let shortened = names.filter { $0.hasPrefix("\(vendor) ") }.map { String($0.dropFirst(vendor.count + 1)) }

        return Set((names + shortened).filter { $0.count >= SearchLocations.minimumNameLength })
    }
}
