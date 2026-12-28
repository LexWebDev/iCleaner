import Foundation
import Testing

@testable import iCleanerCore

struct HistoryDefectsTests {
    private let scene: HistoryScene

    init() throws {
        scene = try HistoryScene()
    }

    private func onlyEntry() async throws -> HistoryEntry {
        let entries = await scene.history.entries()
        try #require(entries.count == 1)

        return entries[0]
    }

    @Test(arguments: ["Application Support/Zed", "Application Support/Zed/Editor", "Containers/dev.zed.Zed"])
    func oldCleaningDoesNotTakeThePlaceOfRemovedData(folder: String) async throws {
        let cache = try scene.mac.addFolder("home/Library/\(folder)/Cache")
        let data = Leftover(
            url: scene.mac.homeLibrary.appending(path: folder), certainty: .certain, reason: .dataFolder)
        await scene.clean(AppPart(url: cache, category: .cache, leftover: data))
        #expect(try await onlyEntry().items.map(\.state) == [.inTrash])

        try FileManager.default.removeItem(at: data.url)

        #expect(try await onlyEntry().items.map(\.state) == [.folderMissing])
    }

    @Test func cleanedCacheReturnsEvenWithoutItsVendorFolder() async throws {
        let url = try scene.mac.addFolder("home/Library/Caches/Mozilla/updates/x/Zed")
        let zed = AppIdentity(bundleURL: URL(filePath: "/x/Zed.app"), bundleIdentifier: "dev.zed.Zed", names: ["Zed"])
        let cache = Leftover(url: url, certainty: .certain, reason: .updaterFolder, category: .cache)
        let remover = AppRemover(
            trash: scene.trash, guard: RemovalGuard(locations: scene.locations, target: zed, webApps: []),
            agents: FakeLaunchAgents(log: EventLog()), journal: scene.journal)
        await remover.clean([AppPart(cache)], of: zed)
        try FileManager.default.removeItem(at: scene.mac.homeLibrary.appending(path: "Caches/Mozilla"))

        #expect(try await onlyEntry().items.map(\.state) == [.inTrash])
    }

    @Test func cleaningOfAFolderNamedLikeAnAppIsACleaning() async throws {
        let app = AppIdentity(bundleURL: scene.zed.bundleURL, bundleIdentifier: "com.example.app", names: ["Zed"])
        let cache = Leftover(
            url: try scene.mac.addFolder("home/Library/Caches/com.example.app"), certainty: .certain,
            reason: .bundleIdentifier, category: .cache)
        let remover = AppRemover(
            trash: scene.trash, guard: RemovalGuard(locations: scene.locations, target: app, webApps: []),
            agents: FakeLaunchAgents(log: EventLog()), journal: scene.journal)

        await remover.clean([AppPart(cache)], of: app)
        #expect(try await onlyEntry().isCleaning)

        try scene.editJournal { $0.replacing("\"cleaning\"", with: "\"other\"") }
        #expect(try await onlyEntry().isCleaning)
    }

    @Test(arguments: ["volume", "owner"])
    func everyMarkIsCompared(field: String) async throws {
        await scene.removeZed()
        let mark = try Regex("\"\(field)\" : (\"[^\"]*\"|[0-9]+)")
        let foreign = field == "owner" ? "7" : "\"x\""
        try scene.editJournal { $0.replacing(mark, with: "\"\(field)\" : \(foreign)") }

        #expect(try await onlyEntry().items.allSatisfy { $0.state == .gone })
    }

    @Test func interruptedRemovalMentionsFilesWithoutARecord() async throws {
        let note = scene.journal.begin(
            scene.zed, isCleaning: false,
            planned: [scene.zed.bundleURL, scene.cache.url, scene.agent.url].map {
                RemovalJournal.PlannedFile(url: $0, category: .data)
            })
        let moved = await scene.trash.trash([scene.zed.bundleURL])
        note.update(try moved.values.map { try $0.get() })
        try FileManager.default.removeItem(at: scene.cache.url)

        let entry = try await onlyEntry()

        #expect(entry.isInterrupted)
        #expect(entry.items.map(\.state) == [.inTrash, .unmarked])
        #expect(entry.items.last?.original.path == scene.cache.url.path)
    }

    @Test func finishedRemovalIsNotInterrupted() async throws {
        await scene.removeZed()

        #expect(try await !onlyEntry().isInterrupted)
    }

    @Test func heldFileReturnsThroughFinder() async throws {
        let file = try scene.mac.addFile("Library/Application Support/Zed")
        let finder = FakeFinder(trashFolder: scene.trashFolder)
        let finderTrash = FinderTrash(
            finder: finder, systemTrash: SystemTrash { _ in throw CocoaError(.fileWriteUnknown) },
            localLibrary: scene.mac.localLibrary, holdingFolder: scene.mac.root.appending(path: "Removed"))
        let note = scene.journal.begin(
            scene.zed, isCleaning: false, planned: [RemovalJournal.PlannedFile(url: file, category: .data)])
        note.finish(try await finderTrash.trash([file]).values.map { try $0.get() })
        #expect(!scene.mac.exists(file))

        let entry = try await onlyEntry()
        #expect(entry.returnable.map(\.whereabouts) == [.holdingFolder])

        #expect(await finderTrash.restore(entry.returnable).allSucceed())
        #expect(scene.mac.exists(file))
    }
}
