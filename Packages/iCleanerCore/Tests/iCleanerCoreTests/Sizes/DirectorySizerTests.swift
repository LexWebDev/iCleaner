import Foundation
import Testing

@testable import iCleanerCore

struct DirectorySizerTests {
    private let mac: FakeMac
    private let sizer = DirectorySizer()

    init() throws {
        mac = try FakeMac()
    }

    @Test func addsUpNestedFiles() async throws {
        let folder = try mac.addFolder("data")
        try mac.addFile("data/first.bin", contents: Data(repeating: 1, count: 100_000))
        try mac.addFile("data/inner/.second.bin", contents: Data(repeating: 2, count: 200_000))

        let size = await sizer.allocatedSize(of: folder)

        #expect(try #require(size) >= 300_000)
        #expect(try #require(size) < 400_000)
    }

    @Test func reportsTheNewestChangeInside() async throws {
        let folder = try mac.addFolder("data/inner")
        let file = try mac.addFile("data/inner/deep.bin")
        let old = Date(timeIntervalSince1970: 1_600_000_000)
        let recent = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: recent], ofItemAtPath: file.path)
        for item in [folder, folder.deletingLastPathComponent()] {
            try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: item.path)
        }

        for await measured in sizer.sizes(of: [folder.deletingLastPathComponent(), file]) {
            #expect(measured.modified == recent)
        }
    }

    @Test func measuresSingleFile() async throws {
        let file = try mac.addFile("single.bin", contents: Data(repeating: 1, count: 50_000))

        #expect(try #require(await sizer.allocatedSize(of: file)) >= 50_000)
    }

    @Test func doesNotFollowLinks() async throws {
        let big = try mac.addFile("outside/big.bin", contents: Data(repeating: 1, count: 500_000))
        let folder = try mac.addFolder("data")
        try FileManager.default.createSymbolicLink(at: folder.appending(path: "file"), withDestinationURL: big)
        let link = mac.root.appending(path: "link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: big.deletingLastPathComponent())

        #expect(try #require(await sizer.allocatedSize(of: folder)) < 10_000)
        #expect(try #require(await sizer.allocatedSize(of: link)) < 10_000)
    }

    @Test func missingItemIsZero() async {
        #expect(await sizer.allocatedSize(of: mac.root.appending(path: "nothing")) == 0)
    }

    @Test func lockedFolderHasUnknownSize() async throws {
        let locked = try mac.addFolder("locked")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: locked.path) }

        #expect(await sizer.allocatedSize(of: locked) == nil)
    }

    @Test func measuresSeveralItemsAtOnce() async throws {
        let first = try mac.addFile("first.bin", contents: Data(repeating: 1, count: 50_000))
        let missing = mac.root.appending(path: "missing")

        let sizes = await sizer.sizes(of: [first, missing]).reduce(into: [URL: Int64?]()) { $0[$1.url] = $1.bytes }

        #expect(sizes.count == 2)
        #expect(try #require(sizes[first] ?? nil) >= 50_000)
        #expect(sizes[missing] == .some(0))
    }
}
