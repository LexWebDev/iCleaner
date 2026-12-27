import Foundation
import Observation
import iCleanerCore

@Observable
final class LeftoversModel {
    private(set) var app: AppIdentity?
    private(set) var isScanning = false
    private(set) var unreadable: [URL] = []
    private(set) var selectedURLs: Set<URL> = []
    var mode = PageMode.remove

    private var cleaningURLs: Set<URL> = []
    private var leftovers: [Leftover] = []
    private var nestedParts: [AppPart] = []
    private var sizes = SizeTable()

    @ObservationIgnored private let scan: (AppIdentity, InstalledApps) -> AsyncStream<ScanEvent>
    @ObservationIgnored private let findParts: (Leftover) async -> [AppPart]
    @ObservationIgnored private let measure: ([URL]) -> AsyncStream<MeasuredSize>
    @ObservationIgnored private var scanning: Task<Void, Never>?
    @ObservationIgnored private var wasEditedByUser = false

    init(
        scan: @escaping (AppIdentity, InstalledApps) -> AsyncStream<ScanEvent> = {
            LeftoverScanner(locations: .system).scan($0, installed: $1)
        },
        findParts: @escaping (Leftover) async -> [AppPart] = { await PartFinder().nestedParts(of: $0) },
        measure: @escaping ([URL]) -> AsyncStream<MeasuredSize> = { DirectorySizer().sizes(of: $0) }
    ) {
        self.scan = scan
        self.findParts = findParts
        self.measure = measure
    }

    var groups: [FileGroup] {
        FileGroup.groups(of: leftovers, nested: nestedParts, mode: mode)
    }

    @discardableResult
    func show(_ newApp: AppIdentity, installed: InstalledApps) -> Task<Void, Never> {
        clear()
        app = newApp
        isScanning = true

        let task = Task {
            for await event in scan(newApp, installed) {
                guard !Task.isCancelled else { return }
                record(event)
            }

            for leftover in leftovers {
                let parts = await findParts(leftover)
                guard !Task.isCancelled else { return }
                record(parts)
            }

            guard !Task.isCancelled else { return }
            isScanning = false

            for await measured in measure(leftovers.map(\.url) + nestedParts.map(\.url)) {
                guard !Task.isCancelled else { return }
                sizes.record(measured)
            }

            guard !Task.isCancelled else { return }
            putBiggestFirst()
        }
        scanning = task

        return task
    }

    func clear() {
        scanning?.cancel()
        app = nil
        mode = .remove
        isScanning = false
        unreadable = []
        selectedURLs = []
        cleaningURLs = []
        leftovers = []
        nestedParts = []
        sizes = SizeTable()
        wasEditedByUser = false
    }

    private func record(_ event: ScanEvent) {
        switch event {
        case .found(let leftover):
            leftovers.append(leftover)

            if leftover.isPreselected {
                selectedURLs.insert(leftover.url)
            }
            if leftover.certainty == .certain, leftover.category == .cache {
                cleaningURLs.insert(leftover.url)
            }
        case .unreadable(let folder):
            unreadable.append(folder)
        }
    }

    private func record(_ parts: [AppPart]) {
        nestedParts += parts
        cleaningURLs.formUnion(parts.filter { $0.category == .cache }.map(\.url))
    }

    private func putBiggestFirst() {
        guard !wasEditedByUser else { return }

        leftovers = biggestFirst(leftovers, url: \.url)
        nestedParts = biggestFirst(nestedParts, url: \.url)
    }

    private func biggestFirst<Item>(_ items: [Item], url: (Item) -> URL) -> [Item] {
        items.enumerated()
            .map { (item: $1, weight: sizes.total(of: [url($1)]), position: $0) }
            .sorted { ($0.weight, $1.position) > ($1.weight, $0.position) }
            .map(\.item)
    }
}

extension LeftoversModel {
    var selectedLeftovers: [Leftover] {
        leftovers.filter { selectedURLs.contains($0.url) && $0.reason != .application }
    }

    var selectedShared: [Leftover] { selectedLeftovers.filter { $0.certainty == .shared } }

    var selectedParts: [AppPart] {
        FileGroup.groups(of: leftovers, nested: nestedParts, mode: .clean)
            .flatMap(\.parts)
            .filter { cleaningURLs.contains($0.url) }
    }

    var canStart: Bool {
        guard app != nil, !isScanning else { return false }

        return mode == .remove || !selectedParts.isEmpty
    }

    func request() -> RemovalRequest? {
        guard let app, canStart else { return nil }
        let urls = [app.bundleURL] + leftovers.map(\.url) + nestedParts.map(\.url)
        let knownSizes = urls.reduce(into: [URL: Int64]()) { found, url in
            if case .known(let bytes) = sizes[url] { found[url] = bytes }
        }

        return RemovalRequest(
            app: app, mode: mode, leftovers: selectedLeftovers, parts: selectedParts, nestedParts: nestedParts,
            sizes: knownSizes)
    }

    func isSelected(_ part: AppPart) -> Bool {
        switch mode {
        case .remove: selectedURLs.contains(part.leftover.url)
        case .clean: cleaningURLs.contains(part.url)
        }
    }

    func canToggle(_ part: AppPart) -> Bool {
        mode == .clean || (!part.isNested && part.category != .application)
    }

    func toggle(_ part: AppPart) {
        guard canToggle(part) else { return }

        set([part], selected: !isSelected(part))
    }

    func canToggle(_ group: FileGroup) -> Bool {
        group.parts.contains(where: canToggle)
    }

    func tick(of group: FileGroup) -> TickState {
        let selectedCount = group.parts.count(where: isSelected)

        if selectedCount == 0 { return .off }

        return selectedCount == group.parts.count ? .on : .mixed
    }

    func toggle(_ group: FileGroup) {
        let parts = group.parts.filter { canToggle($0) && !$0.leftover.mayContainDocuments }

        set(parts, selected: !parts.allSatisfy(isSelected))
    }

    private func set(_ parts: [AppPart], selected: Bool) {
        wasEditedByUser = true
        let urls = parts.map(\.url)

        switch (mode, selected) {
        case (.remove, true): selectedURLs.formUnion(urls)
        case (.remove, false): selectedURLs.subtract(urls)
        case (.clean, true): cleaningURLs.formUnion(urls)
        case (.clean, false): cleaningURLs.subtract(urls)
        }
    }
}

extension LeftoversModel {
    var selectedSize: Int64 {
        sizes.total(of: mode == .remove ? selectedURLs : Set(selectedParts.map(\.url)))
    }

    var isSelectedSizeReady: Bool {
        let urls = mode == .remove ? Array(selectedURLs) : selectedParts.map(\.url)

        return !isScanning && urls.allSatisfy { sizes[$0] != .pending }
    }

    func size(of part: AppPart) -> ItemSize {
        guard !part.isNested, case .known(let bytes) = sizes[part.url] else { return sizes[part.url] }
        let nested = nestedParts.filter { $0.leftover.url == part.url }.map(\.url)

        return .known(max(0, bytes - sizes.total(of: Set(nested))))
    }

    func size(of group: FileGroup) -> ItemSize {
        let partSizes = group.parts.map(size(of:))
        let known = partSizes.compactMap { size in
            if case .known(let bytes) = size { bytes } else { nil }
        }

        if partSizes.contains(.pending) { return .pending }

        return known.isEmpty ? .unknown : .known(known.reduce(0, +))
    }
}
