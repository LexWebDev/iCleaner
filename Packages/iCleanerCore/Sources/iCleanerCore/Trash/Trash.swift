import Foundation

public enum TrashError: Error, Hashable, Sendable {
    case cancelled
    case permissionDenied
    case automationDenied
    case destinationExists
    case notInTrash
    case changedSinceRemoval
    case outsideAllowedFolders
    case sharedNotConfirmed
    case hasOwner
    case applicationMissing
    case failed(String)
}

public struct MovedItem: Sendable, Equatable {
    public let original: URL
    public let trashed: URL?
    public let whereabouts: Whereabouts
    let origin: Origin?

    public enum Whereabouts: Sendable {
        case trash
        case holdingFolder
        case unknown
    }

    public init(original: URL, trashed: URL?) {
        self.init(original: original, trashed: trashed, origin: nil)
    }

    init(original: URL, trashed: URL?, isHeld: Bool = false, origin: Origin?) {
        self.original = original
        self.trashed = trashed
        self.origin = origin

        if trashed == nil {
            whereabouts = .unknown
        } else {
            whereabouts = isHeld ? .holdingFolder : .trash
        }
    }

    struct Origin: Sendable, Equatable {
        let identity: FileIdentity
        let folder: String
        let volume: String?

        init?(of url: URL) {
            guard let identity = FileIdentity(of: url), let folder = FileIdentity.realFolder(of: url) else {
                return nil
            }

            self.identity = identity
            self.folder = folder
            volume = FileMark.volume(at: folder)
        }

        init(identity: FileIdentity, mark: FileMark) {
            self.identity = identity
            folder = mark.folder
            volume = mark.volume
        }
    }
}

public protocol Trash: Sendable {
    func trash(_ urls: [URL]) async -> [URL: Result<MovedItem, TrashError>]
    func restore(_ items: [MovedItem]) async -> [URL: Result<Void, TrashError>]
}
