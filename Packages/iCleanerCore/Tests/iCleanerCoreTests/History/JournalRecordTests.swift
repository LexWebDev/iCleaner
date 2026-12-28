import Foundation
import Testing

@testable import iCleanerCore

struct JournalRecordTests {
    private let mac: FakeMac
    private let journalFolder: URL

    init() throws {
        mac = try FakeMac()
        try mac.addFolder("Trash")
        journalFolder = mac.root.appending(path: "Journal")
    }

    private func onlyRecord() throws -> JournalRecord {
        let files = try FileManager.default.contentsOfDirectory(at: journalFolder, includingPropertiesForKeys: nil)
        try #require(files.count == 1)

        return try JournalRecord(contentsOf: files[0])
    }

    @Test func removalKeepsMarksAndCategories() async throws {
        let bundle = try mac.addApp("Zed", id: "dev.zed.Zed")
        let zed = AppIdentity(bundleURL: bundle, bundleIdentifier: "dev.zed.Zed", names: ["Zed"])
        let cache = Leftover(
            url: try mac.addFile("home/Library/Caches/dev.zed.Zed"), certainty: .certain, reason: .bundleIdentifier,
            category: .cache)
        let remover = AppRemover(
            trash: FakeTrash(folder: mac.root.appending(path: "Trash"), log: EventLog()),
            guard: RemovalGuard(
                locations: SearchLocations(home: mac.home, localLibrary: mac.localLibrary), target: zed, webApps: []),
            agents: FakeLaunchAgents(log: EventLog()), journal: RemovalJournal(folder: journalFolder))

        let report = await remover.remove(RemovalPlan(app: zed, leftovers: [cache], sharedConfirmed: false))

        let record = try onlyRecord()
        #expect(record.bundlePath == bundle.path)
        #expect(record.moved.map(\.category) == [.application, .cache])
        #expect(record.moved.allSatisfy { $0.mark != nil })
        #expect(record.moved.map(\.mark) == report.moved.map(\.mark))
    }

    @Test func recordOfAnEarlierVersionIsReadable() throws {
        let text = """
            {"app": "Zed", "bundleIdentifier": "dev.zed.Zed", "date": "2026-12-27T16:24:07Z",
             "moved": [{"from": "/Applications/Zed.app", "to": "/Users/me/.Trash/Zed.app"}, {"from": "/x"}],
             "planned": ["/Applications/Zed.app", "/x"]}
            """
        let file = try mac.addFile("Journal/old.json", contents: Data(text.utf8))

        let record = try JournalRecord(contentsOf: file)

        #expect(record.app == "Zed")
        #expect(record.bundlePath == nil)
        #expect(record.moved.map(\.to) == ["/Users/me/.Trash/Zed.app", nil])
        #expect(record.moved.allSatisfy { $0.mark == nil && $0.category == nil })
    }
}
