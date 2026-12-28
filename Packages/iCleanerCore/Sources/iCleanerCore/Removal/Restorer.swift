import Foundation

public struct Restorer: Sendable {
    private let trash: any Trash
    private let journal: RemovalJournal

    public init(trash: any Trash, journal: RemovalJournal) {
        self.trash = trash
        self.journal = journal
    }

    public func restore(_ report: RemovalReport) async -> [URL: TrashError] {
        guard !report.moved.isEmpty else { return [:] }

        let results = await trash.restore(report.moved)
        journal.markReturned(
            report.moved.filter { item in
                if case .success = results[item.original] { true } else { false }
            })

        return results.compactMapValues { result in
            if case .failure(let error) = result { error } else { nil }
        }
    }
}
