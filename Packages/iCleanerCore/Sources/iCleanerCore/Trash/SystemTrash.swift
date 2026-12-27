import Foundation

public struct SystemTrash: Trash {
    private let moveToTrash: @Sendable (URL) throws -> URL?

    public init() {
        self.init { url in
            var trashed: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &trashed)

            return trashed as URL?
        }
    }

    init(moveToTrash: @escaping @Sendable (URL) throws -> URL?) {
        self.moveToTrash = moveToTrash
    }

    @concurrent
    public func trash(_ urls: [URL]) async -> [URL: Result<MovedItem, TrashError>] {
        var results: [URL: Result<MovedItem, TrashError>] = [:]

        for url in urls {
            let origin = MovedItem.Origin(of: url)

            do {
                let trashed = try moveToTrash(url)
                results[url] = .success(MovedItem(original: url, trashed: trashed, origin: origin))
            } catch {
                results[url] = .failure(TrashError(error))
            }
        }

        return results
    }

    @concurrent
    public func restore(_ items: [MovedItem]) async -> [URL: Result<Void, TrashError>] {
        var results: [URL: Result<Void, TrashError>] = [:]

        for item in items {
            results[item.original] = Result { () throws(TrashError) in try restore(item) }
        }

        return results
    }

    private func restore(_ item: MovedItem) throws(TrashError) {
        let trashed = try item.locationReadyToRestore()
        let folder = item.original.deletingLastPathComponent()

        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: trashed, to: item.original)
        } catch {
            throw TrashError(error)
        }
    }
}

extension MovedItem {
    func locationReadyToRestore() throws(TrashError) -> URL {
        guard let trashed, FolderInspector.presence(of: trashed) != .missing else { throw .notInTrash }
        guard FolderInspector.presence(of: original) == .missing else { throw .destinationExists }
        guard let origin, FileIdentity(of: trashed) == origin.identity else { throw .changedSinceRemoval }

        let folder = FileIdentity.realFolder(of: original)
        guard folder == nil || folder == origin.folder else { throw .changedSinceRemoval }

        return trashed
    }
}

extension TrashError {
    private static let permissionCodes: Set<CocoaError.Code> = [.fileWriteNoPermission, .fileReadNoPermission]

    init(_ error: any Error) {
        if let error = error as? CocoaError, Self.permissionCodes.contains(error.code) {
            self = .permissionDenied
        } else {
            self = .failed(error.localizedDescription)
        }
    }
}
