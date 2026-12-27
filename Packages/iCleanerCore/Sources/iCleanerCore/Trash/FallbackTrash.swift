import Foundation

public struct FallbackTrash: Trash {
    private let primary: any Trash
    private let fallback: any Trash

    public init(primary: any Trash, fallback: any Trash) {
        self.primary = primary
        self.fallback = fallback
    }

    public func trash(_ urls: [URL]) async -> [URL: Result<MovedItem, TrashError>] {
        let results = await primary.trash(urls)
        let denied = urls.filter { results[$0] == .failure(.permissionDenied) }
        guard !denied.isEmpty else { return results }

        return results.merging(await fallback.trash(denied)) { _, second in second }
    }

    public func restore(_ items: [MovedItem]) async -> [URL: Result<Void, TrashError>] {
        let results = await primary.restore(items)
        let denied = items.filter { item in
            if case .failure(.permissionDenied) = results[item.original] { true } else { false }
        }
        guard !denied.isEmpty else { return results }

        return results.merging(await fallback.restore(denied)) { _, second in second }
    }
}
