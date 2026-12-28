import Foundation

public struct HistoryItem: Sendable, Equatable {
    public enum State: Sendable {
        case inTrash
        case gone
        case returned
        /// Removed by a version that did not remember enough to return the file safely.
        case unmarked
        case refused
        /// The folder the file was taken from is away. Making an empty one would block its return.
        case folderMissing
        case noAccess
    }

    public let original: URL
    public let category: FileCategory
    public let state: State
    let moved: MovedItem?

    public init(original: URL, category: FileCategory, state: State, moved: MovedItem? = nil) {
        self.original = original
        self.category = category
        self.state = state
        self.moved = moved
    }
}

public struct HistoryEntry: Sendable, Equatable, Identifiable {
    public let id: URL
    public let app: AppIdentity
    public let date: Date
    public let isCleaning: Bool
    public let isInterrupted: Bool
    public let items: [HistoryItem]

    public var returnable: [MovedItem] {
        items.filter { $0.state == .inTrash }.compactMap(\.moved)
    }

    public init(
        id: URL, app: AppIdentity, date: Date, isCleaning: Bool, isInterrupted: Bool = false, items: [HistoryItem]
    ) {
        self.id = id
        self.app = app
        self.date = date
        self.isCleaning = isCleaning
        self.isInterrupted = isInterrupted
        self.items = items
    }
}
