import Foundation
import Observation
import iCleanerCore

@Observable
final class HistoryModel {
    private(set) var entries: [HistoryEntry] = []
    private(set) var isLoading = false
    private var sizes = SizeTable()

    @ObservationIgnored private let readEntries: () async -> [HistoryEntry]
    @ObservationIgnored private let measure: ([URL]) -> AsyncStream<MeasuredSize>
    @ObservationIgnored private var loading: Task<Void, Never>?

    init(
        readEntries: @escaping () async -> [HistoryEntry] = { await RemovalHistory.system.entries() },
        measure: @escaping ([URL]) -> AsyncStream<MeasuredSize> = { DirectorySizer().sizes(of: $0) }
    ) {
        self.readEntries = readEntries
        self.measure = measure
    }

    @discardableResult
    func load() -> Task<Void, Never> {
        loading?.cancel()
        isLoading = true

        let task = Task {
            let found = await readEntries()
            guard !Task.isCancelled else { return }

            entries = found
            isLoading = false

            for await measured in measure(found.flatMap(\.returnable).compactMap(\.trashed)) {
                guard !Task.isCancelled else { return }
                sizes.record(measured)
            }
        }
        loading = task

        return task
    }

    func size(of entry: HistoryEntry) -> ItemSize {
        let found = entry.returnable.compactMap(\.trashed).map { sizes[$0] }
        if found.contains(.pending) { return .pending }

        let known = originalSizes(of: entry).values

        return known.isEmpty ? .unknown : .known(known.reduce(0, +))
    }

    func originalSizes(of entry: HistoryEntry) -> [URL: Int64] {
        entry.returnable.reduce(into: [:]) { result, item in
            guard let trashed = item.trashed, case .known(let bytes) = sizes[trashed] else { return }
            result[item.original] = bytes
        }
    }
}
