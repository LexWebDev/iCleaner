import Foundation
import Observation
import iCleanerCore

struct RemovalRequest {
    let app: AppIdentity
    let mode: PageMode
    let leftovers: [Leftover]
    let parts: [AppPart]
    var nestedParts: [AppPart] = []
    var orphans: [OrphanGroup] = []
    let sizes: [URL: Int64]

    var sharingApps: [String] {
        guard mode == .remove else { return [] }

        return Set(leftovers.filter { $0.certainty == .shared }.flatMap(\.sharedWith)).sorted()
    }

    var hasSharedFiles: Bool { mode == .remove && leftovers.contains { $0.certainty == .shared } }
}

struct RestoreOutcome: Equatable {
    let returned: [URL]
    let failures: [URL: TrashError]
    let remaining: [MovedItem]
    var unavailable: [URL: HistoryItem.State] = [:]

    var isComplete: Bool { failures.isEmpty && unavailable.isEmpty }
}

enum RemovalState: Equatable {
    enum Work { case quitting, removing, cleaning, restoring }

    case idle
    case confirmShared([String])
    case confirmQuit
    case confirmForceQuit
    case working(Work)
    case finished(RemovalReport)
    case restored(RestoreOutcome)
}

@Observable
final class RemovalModel {
    static let quitTimeout = Duration.seconds(10)

    private(set) var state = RemovalState.idle {
        didSet {
            runPendingQuit()
            runPendingRestart()
        }
    }
    private(set) var request: RemovalRequest?

    @ObservationIgnored private let runningApps: any RunningApps
    @ObservationIgnored private let perform: (RemovalRequest) async -> RemovalReport
    @ObservationIgnored private let restoreFiles: (RemovalReport) async -> [URL: TrashError]
    @ObservationIgnored private let reload: () -> Void
    @ObservationIgnored private var pendingQuit: (() -> Void)?
    @ObservationIgnored private var pendingRestart: (() -> Void)?
    @ObservationIgnored private let restartGrace: Duration
    @ObservationIgnored private var restartDeadline: ContinuousClock.Instant?

    init(
        runningApps: any RunningApps,
        perform: @escaping (RemovalRequest) async -> RemovalReport,
        restore: @escaping (RemovalReport) async -> [URL: TrashError],
        reload: @escaping () -> Void,
        restartGrace: Duration = .seconds(10)
    ) {
        self.runningApps = runningApps
        self.perform = perform
        restoreFiles = restore
        self.reload = reload
        self.restartGrace = restartGrace
    }

    var isWorking: Bool {
        if case .working = state { true } else { false }
    }

    var canRestore: Bool { !returnableItems.isEmpty }

    var freedSize: Int64 {
        trashedItems.reduce(0) { $0 + (request?.sizes[$1.original] ?? 0) }
    }

    var isFreedSizeExact: Bool {
        trashedItems.allSatisfy { request?.sizes[$0.original] != nil }
    }

    private var trashedItems: [MovedItem] {
        guard case .finished(let report) = state else { return [] }

        return report.moved.filter { $0.whereabouts == .trash }
    }

    var returnedURLs: [URL] {
        if case .restored(let outcome) = state { outcome.returned } else { [] }
    }

    private var returnableItems: [MovedItem] {
        switch state {
        case .finished(let report): report.moved.filter { $0.whereabouts != .unknown }
        case .restored(let outcome): outcome.remaining
        default: []
        }
    }

    /// Files must not be left halfway: when work is going on, the app quits right after it.
    func canQuitNow(orLater quit: @escaping () -> Void) -> Bool {
        guard isWorking else { return true }
        pendingQuit = quit

        return false
    }

    func whenSettled(_ restart: @escaping () -> Void) {
        pendingRestart = restart
        runPendingRestart()
    }

    private func runPendingQuit() {
        guard !isWorking, let quit = pendingQuit else { return }
        pendingQuit = nil

        quit()
    }

    private func runPendingRestart() {
        guard state == .idle, let restart = pendingRestart else { return }
        pendingRestart = nil
        restartDeadline = .now + restartGrace

        restart()
    }

    private var isRestarting: Bool {
        restartDeadline.map { ContinuousClock.now < $0 } ?? false
    }

    @discardableResult
    func start(_ newRequest: RemovalRequest) -> Task<Void, Never>? {
        guard !isRestarting else { return nil }
        guard state == .idle else { return nil }
        request = newRequest

        if newRequest.hasSharedFiles {
            state = .confirmShared(newRequest.sharingApps)
            return nil
        }

        return checkIfRunning(newRequest)
    }

    @discardableResult
    func confirm() -> Task<Void, Never>? {
        guard let request else { return nil }

        switch state {
        case .confirmShared: return checkIfRunning(request)
        case .confirmQuit: return quitAndPerform(request)
        case .confirmForceQuit: return forceQuitAndPerform(request)
        case .idle, .working, .finished, .restored: return nil
        }
    }

    func cancel() {
        guard !isWorking else { return }

        state = .idle
        request = nil
    }

    func dismiss() {
        cancel()
    }

    @discardableResult
    func restore(_ entry: HistoryEntry, sizes: [URL: Int64]) -> Task<Void, Never>? {
        guard !isRestarting, state == .idle, !entry.returnable.isEmpty else { return nil }
        request = RemovalRequest(entry, sizes: sizes)

        let lost = entry.items.filter { $0.state != .inTrash && $0.state != .returned }

        return restore(entry.returnable, unavailable: Dictionary(lost.map { ($0.original, $0.state) }) { $1 })
    }

    @discardableResult
    func restore() -> Task<Void, Never>? {
        let items = returnableItems

        return items.isEmpty ? nil : restore(items, unavailable: unavailable)
    }

    private var unavailable: [URL: HistoryItem.State] {
        if case .restored(let outcome) = state { outcome.unavailable } else { [:] }
    }

    private func restore(
        _ items: [MovedItem], unavailable: [URL: HistoryItem.State]
    ) -> Task<Void, Never> {
        let previouslyReturned = returnedURLs
        state = .working(.restoring)

        return Task {
            let failures = await restoreFiles(RemovalReport(moved: items))
            let remaining = items.filter { item in
                failures[item.original].map { $0 != .notInTrash } ?? false
            }
            let returned = previouslyReturned + items.map(\.original).filter { failures[$0] == nil }
            state = .restored(
                RestoreOutcome(
                    returned: returned, failures: failures, remaining: remaining, unavailable: unavailable))
            reload()
        }
    }

    private func checkIfRunning(_ request: RemovalRequest) -> Task<Void, Never> {
        state = .working(request.work)

        return Task {
            // Leftovers have no app to quit, but an installed one may share their name.
            if request.orphans.isEmpty, await runningApps.isRunning(request.app) {
                state = .confirmQuit
            } else {
                await run(request)
            }
        }
    }

    private func quitAndPerform(_ request: RemovalRequest) -> Task<Void, Never> {
        state = .working(.quitting)

        return Task {
            if await runningApps.quit(request.app, timeout: Self.quitTimeout) {
                await run(request)
            } else {
                state = .confirmForceQuit
            }
        }
    }

    private func forceQuitAndPerform(_ request: RemovalRequest) -> Task<Void, Never> {
        state = .working(.quitting)

        return Task {
            await runningApps.forceQuit(request.app)

            if await runningApps.isRunning(request.app) {
                state = .confirmForceQuit
            } else {
                await run(request)
            }
        }
    }

    private func run(_ request: RemovalRequest) async {
        state = .working(request.work)
        state = .finished(await perform(request))
        reload()
    }
}

extension RemovalRequest {
    fileprivate var work: RemovalState.Work { mode == .remove ? .removing : .cleaning }
}
