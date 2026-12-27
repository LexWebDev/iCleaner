import Foundation

public struct RemovalPlan: Sendable {
    public let app: AppIdentity
    public let leftovers: [Leftover]
    public let sharedConfirmed: Bool

    public init(app: AppIdentity, leftovers: [Leftover], sharedConfirmed: Bool) {
        self.app = app
        self.leftovers = leftovers
        self.sharedConfirmed = sharedConfirmed
    }
}

public struct RemovalReport: Sendable, Equatable {
    public var moved: [MovedItem] = []
    public var failed: [URL: TrashError] = [:]
    public var applicationError: TrashError?
    public var needsRestart = false

    public init(moved: [MovedItem] = []) {
        self.moved = moved
    }
}
