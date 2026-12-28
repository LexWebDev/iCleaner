import Foundation

public struct AppRemover: Sendable {
    private let trash: any Trash
    private let removalGuard: RemovalGuard
    private let agents: any LaunchAgents
    private let journal: RemovalJournal

    public init(trash: any Trash, guard removalGuard: RemovalGuard, agents: any LaunchAgents, journal: RemovalJournal) {
        self.trash = trash
        self.removalGuard = removalGuard
        self.agents = agents
        self.journal = journal
    }

    public func remove(_ plan: RemovalPlan) async -> RemovalReport {
        var report = RemovalReport()
        let application = RemovalJournal.PlannedFile(url: plan.app.bundleURL, category: .application)
        let files = plan.leftovers.map { RemovalJournal.PlannedFile(url: $0.url, category: $0.category) }
        let note = journal.begin(plan.app, isCleaning: false, planned: [application] + files)

        await removeApplication(plan.app, report: &report)
        if report.applicationError == nil {
            note.update(report.moved)
            await removeLeftovers(plan, report: &report)
        }
        note.finish(report.moved)

        return report
    }

    public func clean(_ parts: [AppPart], of app: AppIdentity) async -> RemovalReport {
        var report = RemovalReport()
        var allowed: [RemovalJournal.PlannedFile] = []

        for part in parts where FolderInspector.presence(of: part.url) != .missing {
            do throws(TrashError) {
                try removalGuard.check(part)
                allowed.append(RemovalJournal.PlannedFile(url: part.url, category: part.category))
            } catch {
                report.failed[part.url] = error
            }
        }

        let note = journal.begin(app, isCleaning: true, planned: allowed)
        await trashAll(allowed.map(\.url), report: &report)
        note.finish(report.moved)

        return report
    }

    private func removeApplication(_ app: AppIdentity, report: inout RemovalReport) async {
        let bundle = app.bundleURL
        guard FolderInspector.presence(of: bundle) != .missing, !FolderInspector.isSymbolicLink(bundle) else {
            report.applicationError = .applicationMissing
            return
        }

        do {
            try removalGuard.check(bundle)
        } catch {
            report.applicationError = error
            return
        }

        switch await trash.trash([bundle])[bundle] {
        case .success(let moved): report.moved.append(moved)
        case .failure(let error): report.applicationError = error
        case nil: report.applicationError = .cancelled
        }
    }

    private func removeLeftovers(_ plan: RemovalPlan, report: inout RemovalReport) async {
        var allowed: [URL] = []

        for leftover in plan.leftovers where leftover.reason != .application {
            guard FolderInspector.presence(of: leftover.url) != .missing else { continue }

            do throws(TrashError) {
                guard leftover.certainty != .shared || plan.sharedConfirmed else { throw .sharedNotConfirmed }
                try removalGuard.check(leftover.url)
                allowed.append(leftover.url)
            } catch {
                report.failed[leftover.url] = error
            }
        }

        for url in allowed where removalGuard.kind(of: url) == .launchAgents {
            await agents.bootout(url)
        }

        await trashAll(allowed, report: &report)
        report.needsRestart = report.moved.contains { removalGuard.kind(of: $0.original) == .launchDaemons }
    }

    private func trashAll(_ urls: [URL], report: inout RemovalReport) async {
        let results = urls.isEmpty ? [:] : await trash.trash(urls)

        for url in urls {
            switch results[url] {
            case .success(let moved): report.moved.append(moved)
            case .failure(let error): report.failed[url] = error
            case nil: report.failed[url] = .cancelled
            }
        }
    }
}
