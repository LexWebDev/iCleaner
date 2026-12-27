import Foundation
import Testing

@testable import iCleanerCore

struct DataCleaningTests {
    private let mac: FakeMac
    private let figma: AppIdentity
    private let data: Leftover
    private let nestedCache: AppPart

    init() throws {
        mac = try FakeMac()
        try mac.addFolder("Trash")
        let bundle = try mac.addApp("Figma", id: "com.figma.Desktop")
        figma = AppIdentity(bundleURL: bundle, bundleIdentifier: "com.figma.Desktop", names: ["Figma"])
        try mac.addFile("home/Library/Application Support/Figma/settings.json")
        let cache = try mac.addFile("home/Library/Application Support/Figma/v1/Cache/data")
        let support = mac.homeLibrary.appending(path: "Application Support/Figma")
        data = Leftover(url: support, certainty: .certain, reason: .dataFolder, category: .data)
        nestedCache = AppPart(url: cache.deletingLastPathComponent(), category: .cache, leftover: data)
    }

    private func clean(_ parts: [AppPart]) async -> RemovalReport {
        let log = EventLog()
        let locations = SearchLocations(home: mac.home, localLibrary: mac.localLibrary)
        let remover = AppRemover(
            trash: FakeTrash(folder: mac.root.appending(path: "Trash"), log: log),
            guard: RemovalGuard(locations: locations, target: figma, webApps: []),
            agents: FakeLaunchAgents(log: log),
            journal: RemovalJournal(folder: mac.root.appending(path: "Journal"))
        )

        return await remover.clean(parts, of: figma)
    }

    @Test func clearsCacheAndKeepsTheRest() async throws {
        let caches = try mac.addFile("home/Library/Caches/com.figma.Desktop")
        let leftover = Leftover(url: caches, certainty: .certain, reason: .bundleIdentifier, category: .cache)

        let report = await clean([nestedCache, AppPart(leftover)])

        #expect(report.moved.map(\.original) == [nestedCache.url, caches])
        #expect(report.failed.isEmpty)
        #expect(mac.exists(figma.bundleURL))
        #expect(mac.exists(data.url.appending(path: "settings.json")))
        #expect(mac.exists(data.url.appending(path: "v1")))
    }

    @Test func refusesDataAppAndDoubtfulFiles() async throws {
        let shared = try mac.addFile("home/Library/Caches/shared")
        let parts = [
            AppPart(data),
            AppPart(Leftover(url: figma.bundleURL, certainty: .certain, reason: .application, category: .application)),
            AppPart(Leftover(url: shared, certainty: .shared, reason: .bundleIdentifier, category: .cache)),
        ]

        let report = await clean(parts)

        #expect(report.moved.isEmpty)
        #expect(Set(report.failed.values) == [.outsideAllowedFolders])
        #expect(report.failed.count == 3)
    }

    @Test func refusesNestedPathThatLeavesTheFolder() async throws {
        let documents = try mac.addFolder("home/Documents/Cache").deletingLastPathComponent()
        let link = data.url.appending(path: "link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: documents)
        let dots = try #require(URL(string: data.url.absoluteString + "/../../../Documents/Cache"))
        let candidates = [link.appending(path: "Cache"), dots, documents.appending(path: "Cache"), link]

        let report = await clean(candidates.map { AppPart(url: $0, category: .cache, leftover: data) })

        #expect(report.moved.isEmpty)
        #expect(mac.exists(documents.appending(path: "Cache")))
    }
}
