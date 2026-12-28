import Foundation
import Testing

@testable import iCleanerCore

struct OrphanRemoverTests {
    private static let nobody = InstalledApps(listed: [], all: [])

    private let scene: HistoryScene
    private let log = EventLog()

    init() throws {
        scene = try HistoryScene()
        try scene.mac.addFile("home/Library/Preferences/com.spotify.client.plist")
        try scene.mac.addFolder("home/Library/Caches/com.spotify.client")
        try scene.mac.addFolder("home/Library/Application Support/Caches/cursor-updater")
    }

    private var zedInstalled: InstalledApps { InstalledApps(listed: [scene.zed], all: [scene.zed]) }

    private var finder: OrphanFinder {
        OrphanFinder(
            locations: scene.locations, registry: FakeRegistry(known: []), signatures: FakeSignatures())
    }

    private var remover: OrphanRemover {
        OrphanRemover(
            finder: finder, locations: scene.locations, trash: scene.trash, agents: FakeLaunchAgents(log: log),
            journal: scene.journal)
    }

    @Test func everyAppGetsItsOwnRecord() async throws {
        let groups = await finder.find(installed: zedInstalled).groups
        try #require(groups.map(\.name) == ["Cursor", "Spotify"])

        let report = await remover.remove(groups, installed: zedInstalled)

        #expect(report.moved.count == 3)
        #expect(report.failed.isEmpty)
        #expect(report.applicationError == nil)
        #expect(groups.flatMap(\.files).allSatisfy { !scene.mac.exists($0.url) })
        #expect(scene.mac.exists(scene.cache.url))

        let entries = await scene.history.entries()
        #expect(Set(entries.map(\.app.displayName)) == ["Cursor", "Spotify"])
        #expect(entries.allSatisfy { $0.isCleaning && !$0.isInterrupted })
    }

    @Test func everythingReturnsFromTheHistory() async throws {
        let groups = await finder.find(installed: zedInstalled).groups
        await remover.remove(groups, installed: zedInstalled)

        let entries = await scene.history.entries()
        try #require(entries.count == 2)
        #expect(groups.flatMap(\.files).allSatisfy { !scene.mac.exists($0.url) })

        for entry in entries {
            #expect(entry.items.allSatisfy { $0.state == .inTrash })
            #expect(await scene.trash.restore(entry.returnable).allSucceed())
        }

        #expect(groups.flatMap(\.files).allSatisfy { scene.mac.exists($0.url) })
    }

    @Test func appInstalledAgainKeepsItsFiles() async throws {
        let groups = await finder.find(installed: zedInstalled).groups
        let spotify = AppIdentity(
            bundleURL: URL(filePath: "/x/Spotify.app"), bundleIdentifier: "com.spotify.client", names: ["Spotify"])

        let report = await remover.remove(groups, installed: InstalledApps(listed: [spotify], all: [spotify]))

        #expect(report.moved.map(\.original.lastPathComponent) == ["cursor-updater"])
        #expect(Set(report.failed.values) == [.hasOwner])
        #expect(report.failed.count == 2)
        #expect(scene.mac.exists(scene.mac.homeLibrary.appending(path: "Preferences/com.spotify.client.plist")))
    }

    @Test func fileThatIsNotALeftoverIsRefused() async throws {
        let document = try scene.mac.addFile("home/Documents/book.txt")
        let shared = try scene.mac.addFile("Library/Preferences/com.spotify.client.plist")
        let files = [document, shared].map { Leftover(url: $0, certainty: .certain, reason: .bundleIdentifier) }
        let group = OrphanGroup(id: "com.spotify", name: "Spotify", files: files, modified: nil)

        let report = await remover.remove([group], installed: Self.nobody)

        #expect(report.moved.isEmpty)
        #expect(report.failed.count == 2)
        #expect(scene.mac.exists(document) && scene.mac.exists(shared))
        #expect(await scene.history.entries().isEmpty)
    }

    @Test func guardHasTheLastWord() async throws {
        let caches = scene.mac.homeLibrary.appending(path: "Caches")
        let elsewhere = scene.mac.root.appending(path: "Elsewhere")
        try FileManager.default.moveItem(at: caches, to: elsewhere)
        try FileManager.default.createSymbolicLink(at: caches, withDestinationURL: elsewhere)
        let file = Leftover(
            url: caches.appending(path: "com.spotify.client"), certainty: .certain, reason: .bundleIdentifier)
        let group = OrphanGroup(id: "com.spotify", name: "Spotify", files: [file], modified: nil)
        try #require(await finder.find(installed: zedInstalled).groups.flatMap(\.files).contains { $0.url == file.url })

        let report = await remover.remove([group], installed: zedInstalled)

        #expect(report.failed == [file.url: .outsideAllowedFolders])
        #expect(scene.mac.exists(elsewhere.appending(path: "com.spotify.client")))
    }

    @Test func deadAgentIsUnloadedFirst() async throws {
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["Program": "/nowhere/agent"], format: .xml, options: 0)
        try scene.mac.addFile("home/Library/LaunchAgents/com.sync.tool.plist", contents: plist)
        let groups = await finder.find(installed: zedInstalled).groups.filter { $0.name == "Tool" }

        let report = await remover.remove(groups, installed: zedInstalled)

        #expect(report.moved.count == 1)
        #expect(await log.events == ["bootout com.sync.tool.plist"])
    }
}
