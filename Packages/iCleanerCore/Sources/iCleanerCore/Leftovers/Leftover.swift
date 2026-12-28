import Foundation

public enum Certainty: Sendable {
    case certain
    case possible
    case shared
}

public enum MatchReason: Sendable, Equatable {
    case application
    case bundleIdentifier
    case nestedIdentifier
    case applicationGroup
    case dataFolder
    case vendorFolder
    case nameOnly
    case sameVendor
    case chromeWebApp
    case updaterFolder
    case engineFolder
}

public struct Leftover: Sendable, Hashable, Identifiable {
    public let url: URL
    public let certainty: Certainty
    public let reason: MatchReason
    public let sharedWith: [String]
    public let mayContainDocuments: Bool
    public let category: FileCategory

    public var id: URL { url }

    public var isPreselected: Bool { certainty == .certain && !mayContainDocuments }

    public init(
        url: URL,
        certainty: Certainty,
        reason: MatchReason,
        sharedWith: [String] = [],
        mayContainDocuments: Bool = false,
        category: FileCategory = .data
    ) {
        self.url = url
        self.certainty = certainty
        self.reason = reason
        self.sharedWith = sharedWith
        self.mayContainDocuments = mayContainDocuments
        self.category = category
    }
}
