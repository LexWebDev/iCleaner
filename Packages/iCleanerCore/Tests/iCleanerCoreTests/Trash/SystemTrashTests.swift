import Foundation
import Testing

@testable import iCleanerCore

struct SystemTrashTests {
    private let mac: FakeMac
    private let trash: SystemTrash

    init() throws {
        mac = try FakeMac()
        let trashFolder = try mac.addFolder("Trash")
        trash = SystemTrash { try moveToFolder(trashFolder, item: $0) }
    }

    @Test func movesAndPutsBack() async throws {
        let file = try mac.addFile("home/Library/Caches/dev.zed.Zed/data")

        let moved = try #require(await trash.trash([file])[file]).get()
        #expect(!mac.exists(file))
        #expect(mac.exists(moved.place))

        #expect(await trash.restore([moved]).allSucceed())
        #expect(mac.exists(file))
    }

    @Test func symlinkIsMovedNotItsTarget() async throws {
        let target = try mac.addFile("home/Documents/letter.txt")
        let link = mac.homeLibrary.appending(path: "link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        #expect(await trash.trash([link])[link]?.isSuccess == true)

        #expect(mac.exists(target))
        #expect(!mac.exists(link))
    }

    @Test func missingRightsAreRecognised() async throws {
        let file = try mac.addFile("home/file")
        let refusing = SystemTrash { _ in throw noPermission }

        #expect(await refusing.trash([file]) == [file: .failure(.permissionDenied)])
    }

    @Test func restoreDoesNotOverwrite() async throws {
        let file = try mac.addFile("home/file", contents: Data("old".utf8))
        let moved = try #require(await trash.trash([file])[file]).get()
        try mac.addFile("home/file", contents: Data("new".utf8))

        #expect(await trash.restore([moved])[file]?.failure == .destinationExists)
        #expect(try Data(contentsOf: file) == Data("new".utf8))
        #expect(mac.exists(moved.place))
    }

    @Test func emptiedTrashIsReported() async {
        let file = mac.home.appending(path: "file")
        let items = [MovedItem(original: file, trashed: mac.root.appending(path: "Trash/file"))]

        #expect(await trash.restore(items)[file]?.failure == .notInTrash)
        #expect(await trash.restore([MovedItem(original: file, trashed: nil)])[file]?.failure == .notInTrash)
    }

    @Test func restoreBringsBackAMissingFolder() async throws {
        let file = try mac.addFile("home/Library/Application Support/Google/Chrome")
        let moved = try #require(await trash.trash([file])[file]).get()
        try FileManager.default.removeItem(at: file.deletingLastPathComponent())

        #expect(await trash.restore([moved])[file]?.isSuccess == true)
        #expect(mac.exists(file))
    }
}
