import Foundation

@testable import iCleanerCore

actor EventLog {
    private(set) var events: [String] = []

    func add(_ event: String) {
        events.append(event)
    }
}

struct FakeTrash: Trash {
    let folder: URL
    let log: EventLog
    var refusals: [URL: TrashError] = [:]
    var whileMoving: @Sendable ([URL]) -> Void = { _ in }

    func trash(_ urls: [URL]) async -> [URL: Result<MovedItem, TrashError>] {
        for url in urls {
            await log.add("trash \(url.lastPathComponent)")
        }
        whileMoving(urls)
        let allowed = urls.filter { refusals[$0] == nil }
        let results = await SystemTrash { [folder] in try moveToFolder(folder, item: $0) }.trash(allowed)

        return results.merging(refusals.filter { urls.contains($0.key) }.mapValues { .failure($0) }) { $1 }
    }

    func restore(_ items: [MovedItem]) async -> [URL: Result<Void, TrashError>] {
        await SystemTrash().restore(items)
    }
}

struct FakeLaunchAgents: LaunchAgents {
    let log: EventLog

    func bootout(_ plist: URL) async {
        await log.add("bootout \(plist.lastPathComponent)")
    }
}
