import Foundation

/// Removes what needs administrator rights with the help of Finder.
///
/// Finder's `delete` erases root's files in `/Library` for good, past the Trash. So files from there and
/// from any other folder the user cannot change first go to a holding folder, and then to the Trash.
/// Finder also does not report a cancelled password, so the result is judged by where each file is.
public struct FinderTrash: Trash {
    private let finder: any FinderScripting
    private let systemTrash: SystemTrash
    private let localLibrary: URL
    private let holdingFolder: URL

    public init(finder: any FinderScripting, systemTrash: SystemTrash, localLibrary: URL, holdingFolder: URL) {
        self.finder = finder
        self.systemTrash = systemTrash
        self.localLibrary = localLibrary
        self.holdingFolder = holdingFolder
    }

    public func trash(_ urls: [URL]) async -> [URL: Result<MovedItem, TrashError>] {
        // AppleScript follows links: Finder would remove the target instead.
        let links = urls.filter(FolderInspector.isSymbolicLink)
        let files = urls.filter { !links.contains($0) }
        var results: [URL: Result<MovedItem, TrashError>] = [:]
        links.forEach { results[$0] = .failure(.permissionDenied) }

        let ordinaryItems = files.filter { !needsHoldingFolder($0) }
        results.merge(await delete(ordinaryItems)) { _, new in new }

        for batch in Self.batchesWithUniqueNames(files.filter(needsHoldingFolder)) {
            results.merge(await trashThroughHoldingFolder(batch)) { _, new in new }
        }

        return results
    }

    public func restore(_ items: [MovedItem]) async -> [URL: Result<Void, TrashError>] {
        await FinderRestore(finder: finder).restore(items)
    }

    private func needsHoldingFolder(_ url: URL) -> Bool {
        let parent = url.deletingLastPathComponent().path(percentEncoded: false)
        guard access(parent, W_OK) == 0 else { return true }

        let folder = url.deletingLastPathComponent().resolvingSymlinksInPath().path.lowercased()
        let library = localLibrary.resolvingSymlinksInPath().path.lowercased()

        return folder == library || folder.hasPrefix(library + "/")
    }

    private func delete(_ urls: [URL]) async -> [URL: Result<MovedItem, TrashError>] {
        guard !urls.isEmpty else { return [:] }
        var locations: [URL?] = urls.map { _ in nil }
        var finderError: TrashError?
        let origins = urls.map(MovedItem.Origin.init(of:))

        do {
            locations = try await finder.delete(urls)
        } catch {
            finderError = error
        }

        var results: [URL: Result<MovedItem, TrashError>] = [:]
        for (index, url) in urls.enumerated() {
            let isGone = FolderInspector.presence(of: url) == .missing
            let error = finderError ?? .cancelled
            let moved = MovedItem(original: url, trashed: locations[index], origin: origins[index])
            results[url] = isGone ? .success(moved) : .failure(error)
        }

        return results
    }
}

extension FinderTrash {
    private func trashThroughHoldingFolder(_ urls: [URL]) async -> [URL: Result<MovedItem, TrashError>] {
        let folder = holdingFolder.appending(path: UUID().uuidString)
        let origins = urls.reduce(into: [:]) { $0[$1] = MovedItem.Origin(of: $1) }
        var finderError: TrashError?

        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            return Dictionary(uniqueKeysWithValues: urls.map { ($0, .failure(TrashError(error))) })
        }

        do {
            try await finder.move(urls, to: folder)
        } catch {
            finderError = error
        }

        var results: [URL: Result<MovedItem, TrashError>] = [:]
        var heldItems: [URL: URL] = [:]
        for url in urls {
            let held = folder.appending(path: url.lastPathComponent)

            if FolderInspector.presence(of: url) != .missing {
                results[url] = .failure(finderError ?? .cancelled)
            } else if FolderInspector.presence(of: held) == .missing {
                results[url] = .success(MovedItem(original: url, trashed: nil))
            } else {
                heldItems[url] = held
            }
        }

        for (url, location) in await trashHeld(heldItems) {
            let isHeld = location != nil && location == heldItems[url]
            let moved = MovedItem(original: url, trashed: location, isHeld: isHeld, origin: origins[url])
            results[url] = .success(moved)
        }
        Self.removeIfEmpty(folder)

        return results
    }

    private func trashHeld(_ heldItems: [URL: URL]) async -> [URL: URL?] {
        let heldURLs = Array(heldItems.values)
        var results = await systemTrash.trash(heldURLs)
        let denied = heldURLs.filter { results[$0] == .failure(.permissionDenied) }
        results.merge(await delete(denied)) { _, new in new }

        return heldItems.mapValues { held in
            if case .success(let moved) = results[held] { moved.trashed } else { held }
        }
    }

    private static func removeIfEmpty(_ folder: URL) {
        let path = folder.path(percentEncoded: false)
        let hiddenFile = folder.appending(path: ".DS_Store")

        if (try? FileManager.default.contentsOfDirectory(atPath: path)) == [".DS_Store"] {
            try? FileManager.default.removeItem(at: hiddenFile)
        }
        rmdir(path)
    }

    private static func batchesWithUniqueNames(_ urls: [URL]) -> [[URL]] {
        var batches: [[URL]] = []

        for url in urls {
            let name = url.lastPathComponent.lowercased()
            let freeBatch = batches.firstIndex { batch in
                !batch.contains { $0.lastPathComponent.lowercased() == name }
            }

            if let freeBatch {
                batches[freeBatch].append(url)
            } else {
                batches.append([url])
            }
        }

        return batches
    }
}
