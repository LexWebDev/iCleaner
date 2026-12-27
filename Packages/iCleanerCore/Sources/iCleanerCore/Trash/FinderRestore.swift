import Foundation

struct FinderRestore {
    let finder: any FinderScripting

    func restore(_ items: [MovedItem]) async -> [URL: Result<Void, TrashError>] {
        var results: [URL: Result<Void, TrashError>] = [:]
        var ready: [MovedItem] = []

        for item in items {
            do throws(TrashError) {
                let trashed = try item.locationReadyToRestore()
                guard !FolderInspector.isSymbolicLink(trashed) else { throw .permissionDenied }
                ready.append(item)
            } catch {
                results[item.original] = .failure(error)
            }
        }

        let unchanged = ready.filter(\.keptItsName)
        for group in Dictionary(grouping: unchanged, by: { $0.original.deletingLastPathComponent() }).values {
            results.merge(await move(group)) { _, new in new }
        }

        for item in ready where !item.keptItsName {
            results[item.original] = await restoreRenamed(item)
        }

        return results
    }

    private func move(_ items: [MovedItem]) async -> [URL: Result<Void, TrashError>] {
        guard let folder = items.first?.original.deletingLastPathComponent() else { return [:] }
        var finderError: TrashError?

        do {
            for item in items {
                _ = try item.locationReadyToRestore()
            }
            try await finder.move(items.compactMap(\.trashed), to: folder)
        } catch {
            finderError = error
        }

        var results: [URL: Result<Void, TrashError>] = [:]
        for item in items {
            results[item.original] = Self.result(of: item, finderError: finderError)
        }

        return results
    }

    private static func result(of item: MovedItem, finderError: TrashError?) -> Result<Void, TrashError> {
        guard let identity = FileIdentity(of: item.original) else { return .failure(finderError ?? .cancelled) }

        return identity == item.origin?.identity ? .success(()) : .failure(.changedSinceRemoval)
    }

    /// The Trash renames a file when its name is taken. Finder keeps names while moving,
    /// so the old name has to come back first.
    private func restoreRenamed(_ item: MovedItem) async -> Result<Void, TrashError> {
        guard let trashed = item.trashed else { return .failure(.notInTrash) }
        let oldName = item.original.lastPathComponent
        let folder = trashed.deletingLastPathComponent()
        let renamed = folder.appending(path: oldName)
        let neighbour = MovedAside(renamed, in: folder)
        defer { neighbour?.putBack() }

        do {
            try FileManager.default.moveItem(at: trashed, to: renamed)
        } catch {
            return .failure(TrashError(error))
        }

        let results = await move([MovedItem(original: item.original, trashed: renamed, origin: item.origin)])
        let result = results[item.original] ?? .failure(.notInTrash)

        if case .failure = result {
            try? FileManager.default.moveItem(at: renamed, to: trashed)
        }

        return result
    }
}

extension MovedItem {
    fileprivate var keptItsName: Bool { trashed?.lastPathComponent == original.lastPathComponent }
}

private struct MovedAside {
    private let place: URL
    private let temporaryPlace: URL

    init?(_ url: URL, in folder: URL) {
        guard FolderInspector.presence(of: url) != .missing else { return nil }
        place = url
        temporaryPlace = folder.appending(path: "\(UUID().uuidString) \(url.lastPathComponent)")

        do {
            try FileManager.default.moveItem(at: place, to: temporaryPlace)
        } catch {
            return nil
        }
    }

    func putBack() {
        try? FileManager.default.moveItem(at: temporaryPlace, to: place)
    }
}
