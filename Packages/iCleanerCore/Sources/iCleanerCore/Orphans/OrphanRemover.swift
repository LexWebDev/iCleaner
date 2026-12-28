import Foundation

/// Moves leftovers of removed apps to the Trash. Every app gets its own record, so it can be returned alone.
public struct OrphanRemover: Sendable {
    private let finder: OrphanFinder
    private let locations: SearchLocations
    private let trash: any Trash
    private let agents: any LaunchAgents
    private let journal: RemovalJournal

    public init(
        finder: OrphanFinder, locations: SearchLocations, trash: any Trash, agents: any LaunchAgents,
        journal: RemovalJournal
    ) {
        self.finder = finder
        self.locations = locations
        self.trash = trash
        self.agents = agents
        self.journal = journal
    }

    /// The list on the screen may be old, so the search is repeated: an app could have been installed since.
    @discardableResult
    public func remove(_ groups: [OrphanGroup], installed: InstalledApps) async -> RemovalReport {
        let current = await finder.find(installed: installed).groups.flatMap(\.files)
        let ownerless = Set(current.map(\.url))
        var report = RemovalReport()

        for group in groups {
            await remove(group, ownerless: ownerless, report: &report)
        }

        return report
    }

    private func remove(_ group: OrphanGroup, ownerless: Set<URL>, report: inout RemovalReport) async {
        let app = group.formerApp
        let removalGuard = RemovalGuard(locations: locations, target: app, webApps: [])
        var allowed: [RemovalJournal.PlannedFile] = []

        for file in group.files where FolderInspector.presence(of: file.url) != .missing {
            do throws(TrashError) {
                guard ownerless.contains(file.url) else { throw .hasOwner }
                try removalGuard.check(file.url)
                allowed.append(RemovalJournal.PlannedFile(url: file.url, category: file.category))
            } catch {
                report.failed[file.url] = error
            }
        }

        guard !allowed.isEmpty else { return }
        let urls = allowed.map(\.url)
        let note = journal.begin(app, isCleaning: true, planned: allowed)

        for url in urls where removalGuard.kind(of: url) == .launchAgents {
            await agents.bootout(url)
        }

        let results = await trash.trash(urls)
        let moved = urls.compactMap { try? results[$0]?.get() }
        note.finish(moved)

        report.moved += moved
        for url in urls where !moved.contains(where: { $0.original == url }) {
            report.failed[url] = results[url]?.failure ?? .cancelled
        }
    }
}

extension OrphanGroup {
    /// The app itself is gone, this is what is left to call it by.
    var formerApp: AppIdentity {
        let updater = files.first { $0.reason == .updaterFolder }?.url.lastPathComponent

        return AppIdentity(
            bundleURL: URL(filePath: "/Applications/\(name).app"), bundleIdentifier: id, names: [name],
            updaterFolderName: updater)
    }
}

extension Result {
    fileprivate var failure: Failure? {
        if case .failure(let error) = self { error } else { nil }
    }
}
