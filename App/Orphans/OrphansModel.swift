import Foundation
import Observation
import iCleanerCore

@Observable
final class OrphansModel {
    private(set) var groups: [OrphanGroup] = []
    private(set) var unreadable: [URL] = []
    private(set) var isLoading = false
    private var sizes = SizeTable()
    private var dates: [URL: Date] = [:]
    private var selectedIDs: Set<String> = []

    @ObservationIgnored private let search: () async -> OrphanSearch
    @ObservationIgnored private let measure: ([URL]) -> AsyncStream<MeasuredSize>
    @ObservationIgnored private var loading: Task<Void, Never>?

    init(
        search: @escaping () async -> OrphanSearch = {
            await OrphanFinder.system.find(installed: AppCatalog.system().load())
        },
        measure: @escaping ([URL]) -> AsyncStream<MeasuredSize> = { DirectorySizer().sizes(of: $0) }
    ) {
        self.search = search
        self.measure = measure
    }

    var selectedSize: Int64 { sizes.total(of: Set(selected.flatMap(\.files).map(\.url))) }

    private var selected: [OrphanGroup] { groups.filter(isSelected) }

    @discardableResult
    func load() -> Task<Void, Never> {
        loading?.cancel()
        isLoading = true

        let task = Task {
            let found = await search()
            guard !Task.isCancelled else { return }

            groups = sorted(found.groups)
            unreadable = found.unreadable
            selectedIDs.formIntersection(found.groups.map(\.id))
            isLoading = false

            for await measured in measure(found.groups.flatMap(\.files).map(\.url)) {
                guard !Task.isCancelled else { return }
                sizes.record(measured)
                dates[measured.url] = measured.modified
            }
            groups = sorted(groups)
        }
        loading = task

        return task
    }

    func isSelected(_ group: OrphanGroup) -> Bool {
        selectedIDs.contains(group.id)
    }

    func toggle(_ group: OrphanGroup) {
        selectedIDs.formSymmetricDifference([group.id])
    }

    func size(of group: OrphanGroup) -> ItemSize {
        let found = group.files.map { sizes[$0.url] }
        if found.contains(.pending) { return .pending }
        guard found.contains(where: { $0 != .unknown }) else { return .unknown }

        return .known(sizes.total(of: Set(group.files.map(\.url))))
    }

    /// Nothing is shown until every file is measured: an early date would look older than it is.
    func modified(of group: OrphanGroup) -> Date? {
        guard size(of: group) != .pending else { return nil }

        return group.files.compactMap { dates[$0.url] }.max()
    }

    func request() -> RemovalRequest? {
        guard let first = selected.first else { return nil }
        let name = selected.count == 1 ? first.name : String(localized: "Остатки")
        let parts = selected.flatMap(\.files).map(AppPart.init)
        let known = parts.reduce(into: [URL: Int64]()) { result, part in
            if case .known(let bytes) = sizes[part.url] { result[part.url] = bytes }
        }

        return RemovalRequest(
            app: AppIdentity(
                bundleURL: URL(filePath: "/Applications/\(name).app"), bundleIdentifier: first.id, names: [name]),
            mode: .clean, leftovers: [], parts: parts, orphans: selected, sizes: known)
    }

    private func sorted(_ groups: [OrphanGroup]) -> [OrphanGroup] {
        groups.sorted { bytes(of: $0) > bytes(of: $1) }
    }

    private func bytes(of group: OrphanGroup) -> Int64 {
        sizes.total(of: Set(group.files.map(\.url)))
    }
}
