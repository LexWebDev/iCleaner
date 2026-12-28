import Foundation
import Synchronization
import Testing

@testable import iCleanerCore

struct AppRemoverTests {
    private let mac: FakeMac
    private let log = EventLog()
    private let zed: AppIdentity
    private let cache: Leftover
    private let agent: Leftover

    init() throws {
        mac = try FakeMac()
        try mac.addFolder("Trash")
        let bundle = try mac.addApp("Zed", id: "dev.zed.Zed")
        zed = AppIdentity(bundleURL: bundle, bundleIdentifier: "dev.zed.Zed", names: ["Zed"])
        cache = try Self.leftover(mac.addFile("home/Library/Caches/dev.zed.Zed"))
        agent = try Self.leftover(mac.addFile("home/Library/LaunchAgents/dev.zed.Zed.plist"))
    }

    private static func leftover(_ url: URL, _ certainty: Certainty = .certain) -> Leftover {
        Leftover(url: url, certainty: certainty, reason: .bundleIdentifier)
    }

    private func remover(
        refusals: [URL: TrashError] = [:], journalFolder: URL? = nil,
        whileMoving: @escaping @Sendable ([URL]) -> Void = { _ in }
    ) -> AppRemover {
        AppRemover(
            trash: FakeTrash(
                folder: mac.root.appending(path: "Trash"), log: log, refusals: refusals, whileMoving: whileMoving),
            guard: RemovalGuard(
                locations: SearchLocations(home: mac.home, localLibrary: mac.localLibrary), target: zed, webApps: []),
            agents: FakeLaunchAgents(log: log),
            journal: RemovalJournal(folder: journalFolder ?? mac.root.appending(path: "Journal"))
        )
    }

    private func plan(_ leftovers: [Leftover], sharedConfirmed: Bool = false) -> RemovalPlan {
        RemovalPlan(app: zed, leftovers: leftovers, sharedConfirmed: sharedConfirmed)
    }

    @Test func removesTheAppAndItsFiles() async {
        let report = await remover().remove(plan([cache, agent]))

        #expect(report.moved.map(\.original) == [zed.bundleURL, cache.url, agent.url])
        #expect(report.failed.isEmpty)
        #expect(report.applicationError == nil)
        #expect(!report.needsRestart)
        #expect(!mac.exists(zed.bundleURL))
        #expect(!mac.exists(cache.url))
    }

    @Test(arguments: [TrashError.cancelled, .permissionDenied])
    func appFailureLeavesLeftoversAlone(error: TrashError) async {
        let report = await remover(refusals: [zed.bundleURL: error]).remove(plan([cache, agent]))

        #expect(report.applicationError == error)
        #expect(report.moved.isEmpty)
        #expect(mac.exists(cache.url))
        #expect(await log.events == ["trash Zed.app"])
    }

    @Test func missingAppLeavesLeftoversAlone() async throws {
        try FileManager.default.moveItem(at: zed.bundleURL, to: mac.root.appending(path: "Moved.app"))

        let report = await remover().remove(plan([cache]))

        #expect(report.applicationError == .applicationMissing)
        #expect(report.moved.isEmpty)
        #expect(mac.exists(cache.url))
    }

    @Test func linkedAppLeavesEverythingAlone() async throws {
        let realApp = mac.root.appending(path: "Real.app")
        try FileManager.default.moveItem(at: zed.bundleURL, to: realApp)
        try FileManager.default.createSymbolicLink(at: zed.bundleURL, withDestinationURL: realApp)

        let report = await remover().remove(plan([cache]))

        #expect(report.applicationError == .applicationMissing)
        #expect(mac.exists(zed.bundleURL))
        #expect(mac.exists(cache.url))
    }

    @Test func oneFailedLeftoverDoesNotStopOthers() async {
        let report = await remover(refusals: [cache.url: .cancelled]).remove(plan([cache, agent]))

        #expect(report.failed == [cache.url: .cancelled])
        #expect(report.moved.map(\.original) == [zed.bundleURL, agent.url])
    }

    @Test func unconfirmedSharedFileIsRefused() async {
        let shared = Self.leftover(cache.url, .shared)

        let refused = await remover().remove(plan([shared]))
        #expect(refused.failed == [shared.url: .sharedNotConfirmed])
        #expect(mac.exists(shared.url))
    }

    @Test func confirmedSharedFileIsRemoved() async {
        let shared = Self.leftover(cache.url, .shared)

        let confirmed = await remover().remove(plan([shared], sharedConfirmed: true))
        #expect(confirmed.failed.isEmpty)
        #expect(!mac.exists(shared.url))
    }

    @Test func vanishedFileIsNotAnError() async throws {
        try FileManager.default.removeItem(at: cache.url)

        let report = await remover().remove(plan([cache]))

        #expect(report.failed.isEmpty)
        #expect(report.moved.map(\.original) == [zed.bundleURL])
    }

    @Test func outsiderIsRefusedWithoutTouchingIt() async throws {
        let letter = try Self.leftover(mac.addFile("home/Documents/letter.txt"))

        let report = await remover().remove(plan([letter, cache]))

        #expect(report.failed == [letter.url: .outsideAllowedFolders])
        #expect(mac.exists(letter.url))
        #expect(!mac.exists(cache.url))
    }

    @Test func agentIsBootedOutBeforeTrashing() async throws {
        _ = await remover().remove(plan([cache, agent]))

        let events = await log.events
        let bootout = try #require(events.firstIndex(of: "bootout dev.zed.Zed.plist"))
        let trashing = try #require(events.firstIndex(of: "trash dev.zed.Zed.plist"))
        #expect(events.first == "trash Zed.app")
        #expect(bootout < trashing)
        #expect(events.count { $0.hasPrefix("bootout") } == 1)
    }

    @Test func daemonSetsNeedsRestart() async throws {
        let daemon = try Self.leftover(mac.addFile("Library/LaunchDaemons/dev.zed.Zed.plist"))

        #expect(await remover().remove(plan([daemon])).needsRestart)
    }

    @Test func daemonThatStayedDoesNotNeedRestart() async throws {
        let daemon = try Self.leftover(mac.addFile("Library/LaunchDaemons/dev.zed.Zed.plist"))

        #expect(await !remover(refusals: [daemon.url: .cancelled]).remove(plan([daemon])).needsRestart)
    }

    @Test func restorePutsEverythingBack() async {
        let trash = FakeTrash(folder: mac.root.appending(path: "Trash"), log: log)
        let journal = RemovalJournal(folder: mac.root.appending(path: "Journal"))
        let report = await remover().remove(plan([cache, agent]))

        #expect(await Restorer(trash: trash, journal: journal).restore(report).isEmpty)

        for url in [zed.bundleURL, cache.url, agent.url] {
            #expect(mac.exists(url))
        }
    }

    @Test func journalKeepsOldAndNewPaths() async throws {
        let report = await remover().remove(plan([cache]))

        let folder = mac.root.appending(path: "Journal")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        let text = try String(contentsOf: #require(files.first), encoding: .utf8)
        #expect(files.count == 1)
        #expect(text.contains("dev.zed.Zed"))
        for item in report.moved {
            #expect(text.contains(item.original.path))
            #expect(text.contains(item.place.path))
        }
    }

    @Test func journalIsWrittenBeforeFilesMove() async throws {
        let folder = mac.root.appending(path: "Journal")
        let notes = Mutex<[String]>([])
        let remover = remover { _ in
            let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            let text = files?.first.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            notes.withLock { $0.append(text ?? "") }
        }

        let report = await remover.remove(plan([cache]))

        let recorded = notes.withLock { $0 }
        #expect(recorded.count == 2)
        #expect(recorded.allSatisfy { $0.contains(cache.url.path) && $0.contains(zed.bundleURL.path) })
        #expect(try recorded.last?.contains(#require(report.moved.first).place.path) == true)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 1)
    }

    @Test func nothingMovedLeavesNoNote() async throws {
        _ = await remover(refusals: [zed.bundleURL: .cancelled]).remove(plan([cache]))

        let folder = mac.root.appending(path: "Journal")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test func brokenJournalDoesNotStopRemoval() async throws {
        let file = try mac.addFile("not-a-folder")

        let report = await remover(journalFolder: file).remove(plan([cache]))

        #expect(report.moved.count == 2)
        #expect(report.applicationError == nil)
    }
}
