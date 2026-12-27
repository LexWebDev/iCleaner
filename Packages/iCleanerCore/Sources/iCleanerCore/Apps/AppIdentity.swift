import Foundation

public struct AppIdentity: Sendable, Hashable, Identifiable {
    public let bundleURL: URL
    public let bundleIdentifier: String
    public let names: [String]
    public let nestedIdentifiers: Set<String>
    public let applicationGroups: Set<String>
    public let teamIdentifier: String?
    public let version: String?
    public let updaterFolderName: String?

    public var id: URL { bundleURL }

    public var displayName: String { names.first ?? bundleIdentifier }

    public init(
        bundleURL: URL,
        bundleIdentifier: String,
        names: [String],
        nestedIdentifiers: Set<String> = [],
        applicationGroups: Set<String> = [],
        teamIdentifier: String? = nil,
        version: String? = nil,
        updaterFolderName: String? = nil
    ) {
        self.bundleURL = bundleURL
        self.bundleIdentifier = bundleIdentifier
        self.names = names
        self.nestedIdentifiers = nestedIdentifiers
        self.applicationGroups = applicationGroups
        self.teamIdentifier = teamIdentifier
        self.version = version
        self.updaterFolderName = updaterFolderName
    }
}
