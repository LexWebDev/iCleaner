import Foundation

public struct RemovalJournal: Sendable {
    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// Written before the first file moves: if iCleaner is stopped halfway, the note is already there.
    func begin(_ app: AppIdentity, planned: [URL]) -> JournalNote {
        let date = Date.now
        let day = date.formatted(.iso8601.year().month().day())
        let file = folder.appending(path: "\(day) \(UUID().uuidString).json")
        let note = JournalNote(file: file, app: app, date: date, planned: planned.map(\.path))
        note.update([])

        return note
    }
}

struct JournalNote: Sendable {
    private struct Item: Encodable {
        let from: String
        let to: String?
    }

    private struct Contents: Encodable {
        let app: String
        let bundleIdentifier: String
        let date: Date
        let planned: [String]
        let moved: [Item]
    }

    let file: URL
    let app: AppIdentity
    let date: Date
    let planned: [String]

    func update(_ moved: [MovedItem]) {
        let items = moved.map { Item(from: $0.original.path, to: $0.trashed?.path) }
        let contents = Contents(
            app: app.displayName, bundleIdentifier: app.bundleIdentifier, date: date, planned: planned, moved: items)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601

        let folder = file.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? encoder.encode(contents).write(to: file, options: .atomic)
    }

    func finish(_ moved: [MovedItem]) {
        if moved.isEmpty {
            try? FileManager.default.removeItem(at: file)
        } else {
            update(moved)
        }
    }
}
