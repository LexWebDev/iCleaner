import Foundation

public struct RemovalJournal: Sendable {
    struct PlannedFile: Sendable {
        let url: URL
        let category: FileCategory
    }

    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// Written before the first file moves: if iCleaner is stopped halfway, the note is already there.
    func begin(_ app: AppIdentity, isCleaning: Bool, planned: [PlannedFile]) -> JournalNote {
        let date = Date.now
        let day = date.formatted(.iso8601.year().month().day())
        let file = folder.appending(path: "\(day) \(UUID().uuidString).json")
        let note = JournalNote(file: file, app: app, isCleaning: isCleaning, date: date, planned: planned)
        note.update([])

        return note
    }

    func markReturned(_ items: [MovedItem]) {
        guard !items.isEmpty else { return }
        let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)

        for file in files ?? [] where file.pathExtension == "json" {
            guard var record = try? JournalRecord(contentsOf: file) else { continue }
            let positions = record.moved.indices.filter { index in
                items.contains { record.moved[index].describes($0) }
            }
            guard !positions.isEmpty else { continue }

            positions.forEach { record.moved[$0].returned = true }
            try? record.write(to: file)
        }
    }
}

extension JournalRecord.Item {
    fileprivate func describes(_ item: MovedItem) -> Bool {
        from == item.original.path && to == item.trashed?.path && mark == item.mark
    }
}

struct JournalNote: Sendable {
    let file: URL
    let app: AppIdentity
    let isCleaning: Bool
    let date: Date
    let planned: [RemovalJournal.PlannedFile]

    func update(_ moved: [MovedItem], isFinished: Bool = false) {
        let categories = Dictionary(planned.map { ($0.url, $0.category) }) { first, _ in first }
        let items = moved.map { item in
            JournalRecord.Item(
                from: item.original.path, to: item.trashed?.path, mark: item.mark, category: categories[item.original])
        }
        let record = JournalRecord(
            app: app.displayName, bundleIdentifier: app.bundleIdentifier, bundlePath: app.bundleURL.path,
            cleaning: isCleaning, finished: isFinished, date: date, planned: planned.map(\.url.path), moved: items)

        let folder = file.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? record.write(to: file)
    }

    func finish(_ moved: [MovedItem]) {
        if moved.isEmpty {
            try? FileManager.default.removeItem(at: file)
        } else {
            update(moved, isFinished: true)
        }
    }
}
