import Foundation
import Observation
import iCleanerCore

@Observable
final class AppListModel {
    private(set) var installed = InstalledApps(listed: [], all: [])
    private(set) var isLoading = false
    private var sizes = SizeTable()

    var query = ""
    var selection: AppIdentity?
    var page = OpenPage.apps

    @ObservationIgnored private let loadApps: () async -> InstalledApps
    @ObservationIgnored private let measure: (InstalledApps) -> AsyncStream<MeasuredSize>
    @ObservationIgnored private var loading: Task<Void, Never>?

    init(
        loadApps: @escaping () async -> InstalledApps = { await AppCatalog.system().load() },
        measure: @escaping (InstalledApps) -> AsyncStream<MeasuredSize> = {
            FootprintMeter(scanner: LeftoverScanner(locations: .system)).footprints(of: $0)
        }
    ) {
        self.loadApps = loadApps
        self.measure = measure
    }

    var highlighted: AppIdentity? {
        get { page == .apps ? selection : nil }
        set {
            guard newValue != nil || page == .apps else { return }
            page = .apps
            selection = newValue
        }
    }

    var visibleApps: [AppIdentity] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return installed.listed }

        return installed.listed.filter { $0.displayName.localizedStandardContains(text) }
    }

    func toggle(_ newPage: OpenPage) {
        page = page == newPage ? .apps : newPage
    }

    func size(of app: AppIdentity) -> ItemSize {
        sizes[app.bundleURL]
    }

    @discardableResult
    func load() -> Task<Void, Never> {
        loading?.cancel()

        let task = Task {
            isLoading = true
            let apps = await loadApps()
            guard !Task.isCancelled else { return }

            installed = apps
            isLoading = false
            selection = apps.listed.first { $0.bundleURL == selection?.bundleURL }

            for await measured in measure(apps) where !Task.isCancelled {
                sizes.record(measured)
            }
        }
        loading = task

        return task
    }
}
