import Foundation

/// Files left by one app that is not on this Mac any more.
public struct OrphanGroup: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let files: [Leftover]
    public let modified: Date?

    public var certainty: Certainty { files.allSatisfy { $0.certainty == .certain } ? .certain : .possible }

    public init(id: String, name: String, files: [Leftover], modified: Date?) {
        self.id = id
        self.name = name
        self.files = files
        self.modified = modified
    }
}

public struct OrphanSearch: Sendable, Equatable {
    public let groups: [OrphanGroup]
    public let unreadable: [URL]

    public init(groups: [OrphanGroup], unreadable: [URL] = []) {
        self.groups = groups
        self.unreadable = unreadable
    }
}
