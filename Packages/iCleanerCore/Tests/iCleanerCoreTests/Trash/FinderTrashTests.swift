import Foundation
import Testing

@testable import iCleanerCore

struct FinderTrashTests {
    private let mac: FakeMac
    private let trashFolder: URL
    private let holding: URL

    init() throws {
        mac = try FakeMac()
        trashFolder = try mac.addFolder("Trash")
        holding = mac.homeLibrary.appending(path: "Application Support/iCleaner/Removed")
    }

    private func finderTrash(_ finder: FakeFinder, heldFilesNeedFinder: Bool = false) -> FinderTrash {
        let systemTrash = SystemTrash { [trashFolder] item in
            if heldFilesNeedFinder { throw noPermission }
            return try moveToFolder(trashFolder, item: item)
        }

        return FinderTrash(
            finder: finder, systemTrash: systemTrash, localLibrary: mac.localLibrary, holdingFolder: holding)
    }

    @Test func fallbackSendsAllDeniedFilesInOneCall() async throws {
        let files = try ["One.app", "Two.app", "Three.app"].map { try mac.addFolder("Applications/\($0)") }
        let finder = FakeFinder(trashFolder: trashFolder)
        let trash = FallbackTrash(primary: SystemTrash { _ in throw noPermission }, fallback: finderTrash(finder))

        let results = await trash.trash(files)

        #expect(await finder.deleted == [files])
        #expect(results.count == 3)
        #expect(results.allSucceed())
    }

    @Test func fallbackIsNotAskedAboutOtherErrors() async throws {
        let file = try mac.addFile("home/file")
        let finder = FakeFinder(trashFolder: trashFolder)
        let broken = SystemTrash { _ in throw CocoaError(.fileWriteOutOfSpace) }

        let results = await FallbackTrash(primary: broken, fallback: finderTrash(finder)).trash([file])

        #expect(results[file]?.isSuccess == false)
        #expect(await finder.deleted.isEmpty)
    }

    @Test(arguments: [true, false])
    func libraryItemsAreNeverDeletedDirectly(heldFilesNeedFinder: Bool) async throws {
        let daemon = try mac.addFile("Library/LaunchDaemons/com.docker.socket.plist")
        let folder = try mac.addFolder("Library/Application Support/Docker")
        let finder = FakeFinder(trashFolder: trashFolder)

        let results = await finderTrash(finder, heldFilesNeedFinder: heldFilesNeedFinder).trash([daemon, folder])

        #expect(await finder.moved == [[daemon, folder]])
        let deletedDirectly = await finder.deleted.joined().filter { item in
            !mac.relativePath(of: item).contains("iCleaner/Removed/")
        }
        #expect(deletedDirectly.isEmpty)
        for item in [daemon, folder] {
            let moved = try #require(results[item]).get()
            #expect(moved.original == item)
            #expect(mac.relativePath(of: moved.place).hasPrefix("Trash/"))
            #expect(!mac.exists(item))
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: holding.path).isEmpty)
    }

    @Test func itemStuckInHoldingFolderCanBeRestored() async throws {
        let folder = try mac.addFolder("Library/Application Support/Docker")
        let finder = FakeFinder(trashFolder: trashFolder, delete: .cancelsSilently)
        let trash = finderTrash(finder, heldFilesNeedFinder: true)

        let moved = try #require(await trash.trash([folder])[folder]).get()
        #expect(mac.relativePath(of: moved.place).contains("iCleaner/Removed/"))
        #expect(moved.whereabouts == .holdingFolder)

        #expect(await trash.restore([moved])[folder]?.isSuccess == true)
        #expect(mac.exists(folder))
    }

    @Test func itemsFromAnyLockedFolderGoThroughTheHoldingFolder() async throws {
        let app = try mac.addFolder("Applications/Utilities/Tool.app")
        let finder = FakeFinder(trashFolder: trashFolder)
        let utilities = app.deletingLastPathComponent()
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: utilities.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: utilities.path) }

        _ = await finderTrash(finder).trash([app])

        #expect(await finder.moved == [[app]])
        #expect(await finder.deleted.isEmpty)
    }

    @Test func fileThatWentNowhereKnownIsNotCalledTrashed() async throws {
        let app = try mac.addFolder("Applications/Docker.app")
        let finder = FakeFinder(trashFolder: trashFolder, delete: .erases)

        let moved = try #require(await finderTrash(finder).trash([app])[app]).get()

        #expect(moved.whereabouts == .unknown)
    }

    @Test(arguments: [FakeFinder.Mood.works, .cancelsSilently])
    func takenNameInTheTrashDoesNotPreventRestore(mood: FakeFinder.Mood) async throws {
        let daemon = try mac.addFile("Library/LaunchDaemons/com.docker.plist", contents: Data("new".utf8))
        let older = try mac.addFile("Trash/com.docker.plist", contents: Data("old".utf8))
        let moved = try #require(await finderTrash(FakeFinder(trashFolder: trashFolder)).trash([daemon])[daemon]).get()

        let restoring = finderTrash(FakeFinder(trashFolder: trashFolder, move: mood))
        let isRestored = await restoring.restore([moved])[daemon]?.isSuccess

        #expect(isRestored == (mood == .works))
        #expect(mac.exists(daemon) == (mood == .works))
        #expect(mac.exists(moved.place) == (mood != .works))
        #expect(try Data(contentsOf: older) == Data("old".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: trashFolder.path).count == (mood == .works ? 1 : 2))
    }

    @Test func holdingFolderIsRemovedAfterwards() async throws {
        let daemon = try mac.addFile("Library/LaunchDaemons/com.docker.plist")

        _ = await finderTrash(FakeFinder(trashFolder: trashFolder)).trash([daemon])

        #expect(try FileManager.default.contentsOfDirectory(atPath: holding.path).isEmpty)
    }

    @Test func equalNamesFromLibraryDoNotCollide() async throws {
        let agent = try mac.addFile("Library/LaunchAgents/com.x.app.plist", contents: Data("agent".utf8))
        let settings = try mac.addFile("Library/Preferences/com.x.app.plist", contents: Data("settings".utf8))
        let trash = finderTrash(FakeFinder(trashFolder: trashFolder))

        let moved = try await trash.trash([agent, settings]).values.map { try $0.get() }
        #expect(Set(moved.compactMap(\.trashed)).count == 2)

        #expect(await trash.restore(moved).allSucceed())
        #expect(try Data(contentsOf: agent) == Data("agent".utf8))
        #expect(try Data(contentsOf: settings) == Data("settings".utf8))
    }

    @Test func cancelledFinderKeepsReportHonest() async throws {
        let app = try mac.addFolder("Applications/Docker.app")
        let daemon = try mac.addFile("Library/LaunchDaemons/com.docker.socket.plist")
        let finder = FakeFinder(trashFolder: trashFolder, move: .cancelsSilently, delete: .cancelsSilently)

        let results = await finderTrash(finder).trash([app, daemon])

        #expect(results == [app: .failure(.cancelled), daemon: .failure(.cancelled)])
        #expect(mac.exists(app))
        #expect(mac.exists(daemon))
    }

    @Test func replacedFileIsNotRestoredWithAdministratorRights() async throws {
        let daemon = try mac.addFile("Library/LaunchDaemons/com.docker.socket.plist")
        let finder = FakeFinder(trashFolder: trashFolder)
        let trash = finderTrash(finder)
        let moved = try #require(await trash.trash([daemon])[daemon]).get()
        try FileManager.default.removeItem(at: moved.place)
        try Data("evil".utf8).write(to: moved.place)

        #expect(await trash.restore([moved])[daemon]?.failure == .changedSinceRemoval)
        #expect(!mac.exists(daemon))
    }

    @Test func fileReplacedDuringThePasswordIsReported() async throws {
        let daemon = try mac.addFile("Library/LaunchDaemons/com.docker.socket.plist")
        let finder = FakeFinder(trashFolder: trashFolder)
        let trash = finderTrash(finder)
        let moved = try #require(await trash.trash([daemon])[daemon]).get()
        await finder.interfere {
            try? FileManager.default.removeItem(at: moved.place)
            try? Data("evil".utf8).write(to: moved.place)
        }

        #expect(await trash.restore([moved])[daemon]?.failure == .changedSinceRemoval)
    }

    @Test func redirectedFolderIsNotRestoredInto() async throws {
        let helper = try mac.addFile("Library/Application Support/Docker/helper")
        let trash = finderTrash(FakeFinder(trashFolder: trashFolder))
        let moved = try #require(await trash.trash([helper])[helper]).get()
        let folder = helper.deletingLastPathComponent()
        let elsewhere = try mac.addFolder("elsewhere")
        try FileManager.default.removeItem(at: folder)
        try FileManager.default.createSymbolicLink(at: folder, withDestinationURL: elsewhere)

        #expect(await trash.restore([moved])[helper]?.failure == .changedSinceRemoval)
        #expect(!mac.exists(elsewhere.appending(path: "helper")))
    }

    @Test func refusedAutomationIsReported() async throws {
        let app = try mac.addFolder("Applications/Docker.app")
        let finder = FakeFinder(trashFolder: trashFolder, delete: .refusesAutomation)

        #expect(await finderTrash(finder).trash([app]) == [app: .failure(.automationDenied)])
    }

    @Test func finderNeverReceivesALink() async throws {
        let target = try mac.addFile("home/Documents/letter.txt")
        try mac.addFolder("Library/Caches")
        let link = mac.localLibrary.appending(path: "Caches/link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        let finder = FakeFinder(trashFolder: trashFolder)

        #expect(await finderTrash(finder).trash([link]) == [link: .failure(.permissionDenied)])
        #expect(await finder.moved.isEmpty)
        #expect(await finder.deleted.isEmpty)
    }
}
