import Foundation
import Testing

@testable import iCleanerCore

struct RemovalHistoryTests {
    private let scene: HistoryScene

    init() throws {
        scene = try HistoryScene()
    }

    private func states(of entry: HistoryEntry) -> [HistoryItem.State] {
        entry.items.map(\.state)
    }

    @Test func noJournalMeansEmptyHistory() async {
        #expect(await scene.history.entries().isEmpty)
    }

    @Test func removedAppCanBeReturnedFromTheHistory() async throws {
        await scene.removeZed()

        let entry = try #require(await scene.history.entries().first)
        #expect(entry.app.displayName == "Zed")
        #expect(entry.app.bundleURL.path == scene.zed.bundleURL.path)
        #expect(!entry.isCleaning)
        #expect(entry.items.map(\.category) == [.application, .cache, .data])
        #expect(entry.returnable.count == 3)

        let results = await scene.trash.restore(entry.returnable)

        #expect(results.allSucceed())
        for url in [scene.zed.bundleURL, scene.cache.url, scene.agent.url] {
            #expect(scene.mac.exists(url))
        }
    }

    @Test func newestEntryComesFirstAndBrokenOnesAreSkipped() async throws {
        for (name, day) in [("a", "2026-12-27"), ("b", "2026-12-29"), ("c", "2026-12-28")] {
            let text = """
                {"app": "\(name)", "bundleIdentifier": "org.\(name).app", "date": "\(day)T10:00:00Z",
                 "moved": [], "planned": ["/x"]}
                """
            try scene.mac.addFile("Journal/\(name).json", contents: Data(text.utf8))
        }
        try scene.mac.addFile("Journal/broken.json", contents: Data("{".utf8))
        try scene.mac.addFile("Journal/.DS_Store")

        #expect(await scene.history.entries().map(\.app.displayName) == ["b", "c", "a"])
    }

    @Test func emptiedTrashIsNoticed() async throws {
        let report = await scene.removeZed()
        try FileManager.default.removeItem(at: #require(report.moved[1].trashed))

        let entry = try #require(await scene.history.entries().first)

        #expect(states(of: entry) == [.inTrash, .gone, .inTrash])
    }

    @Test func anotherFileWithTheSameNameIsNotOurs() async throws {
        let report = await scene.removeZed()
        let trashed = try #require(report.moved[1].trashed)
        try FileManager.default.moveItem(at: trashed, to: scene.mac.root.appending(path: "elsewhere"))
        try Data("foreign".utf8).write(to: trashed)

        let entry = try #require(await scene.history.entries().first)

        #expect(states(of: entry) == [.inTrash, .gone, .inTrash])
    }

    @Test func takenPlaceIsNotOverwritten() async throws {
        await scene.removeZed()
        try scene.mac.addFile("home/Library/Caches/dev.zed.Zed", contents: Data("new".utf8))

        let entry = try #require(await scene.history.entries().first)
        let results = await scene.trash.restore(entry.returnable)

        #expect(results[scene.cache.url]?.failure == .destinationExists)
        #expect(try String(contentsOf: scene.cache.url, encoding: .utf8) == "new")
    }

    @Test func recordWithoutMarksCannotBeReturned() async throws {
        await scene.removeZed()
        try scene.editJournal { $0.replacing("\"mark\"", with: "\"other\"") }

        let entry = try #require(await scene.history.entries().first)

        #expect(states(of: entry) == [.unmarked, .unmarked, .unmarked])
        #expect(entry.returnable.isEmpty)
    }

    @Test func editedJournalCannotSendFilesElsewhere() async throws {
        await scene.removeZed()
        try scene.editJournal { $0.replacing("home/Library/Caches", with: "home/Documents") }

        let entry = try #require(await scene.history.entries().first)

        #expect(states(of: entry) == [.inTrash, .refused, .inTrash])
    }

    @Test func recordedFolderMustMatchThePlace() async throws {
        await scene.removeZed()
        let documents = try scene.mac.addFolder("home/Documents")
        let caches = scene.mac.homeLibrary.appending(path: "Caches")
        let folder = "\"folder\" : \"\(FileIdentity.realFolder(of: scene.cache.url) ?? "")\""
        let forged = "\"folder\" : \"\(FileIdentity.realFolder(of: documents.appending(path: "x")) ?? "")\""
        try scene.editJournal { $0.replacing(folder, with: forged) }

        #expect(states(of: try #require(await scene.history.entries().first)) == [.inTrash, .refused, .inTrash])

        try FileManager.default.removeItem(at: caches)
        #expect(states(of: try #require(await scene.history.entries().first)) == [.inTrash, .refused, .inTrash])
    }

    @Test func missingFolderIsCreatedAgain() async throws {
        await scene.removeZed()
        try FileManager.default.removeItem(at: scene.mac.homeLibrary.appending(path: "Caches"))

        let entry = try #require(await scene.history.entries().first)
        let results = await scene.trash.restore(entry.returnable)

        #expect(results.count == 3)
        #expect(results.allSucceed())
    }

    @Test func closedTrashIsNotTakenForAnEmptyOne() async throws {
        await scene.removeZed()
        let path = scene.trashFolder.path
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: path) }

        let entry = try #require(await scene.history.entries().first)

        #expect(states(of: entry) == [.noAccess, .noAccess, .noAccess])
    }

    @Test func returnFromTheSummaryIsSeenInTheHistory() async throws {
        let report = await scene.removeZed()

        let failures = await Restorer(trash: scene.trash, journal: scene.journal).restore(report)

        #expect(failures.isEmpty)
        let entry = try #require(await scene.history.entries().first)
        #expect(states(of: entry) == [.returned, .returned, .returned])
    }

    @Test func onlyReturnedFilesAreMarked() async throws {
        await scene.removeZed()
        try scene.mac.addFile("home/Library/Caches/dev.zed.Zed", contents: Data("new".utf8))
        let entry = try #require(await scene.history.entries().first)

        _ = await Restorer(trash: scene.trash, journal: scene.journal)
            .restore(RemovalReport(moved: entry.returnable))

        let updated = try #require(await scene.history.entries().first)
        #expect(states(of: updated) == [.returned, .inTrash, .returned])
        #expect(updated.date == entry.date)
    }
}
