import Foundation
import Testing

@testable import iCleanerCore

struct PartFinderTests {
    private let mac: FakeMac
    private let support: URL

    init() throws {
        mac = try FakeMac()
        support = try mac.addFolder("home/Library/Application Support/Figma")
    }

    private func dataLeftover(_ url: URL, _ certainty: Certainty = .certain) -> Leftover {
        Leftover(url: url, certainty: certainty, reason: .dataFolder, category: .data)
    }

    private func parts(of leftover: Leftover, rules: [MediaRule] = []) async -> [String: FileCategory] {
        await PartFinder(mediaRules: rules).nestedParts(of: leftover).reduce(into: [:]) { found, part in
            found[String(mac.relativePath(of: part.url).dropFirst("home/Library/".count))] = part.category
        }
    }

    @Test func findsBrowserCachesInsideData() async throws {
        for folder in [
            "Cache/Cache_Data", "Code Cache/js", "Partitions/main/GPUCache", "Local Storage", "logs", "my-cache",
        ] {
            try mac.addFile("home/Library/Application Support/Figma/\(folder)/file")
        }

        #expect(
            await parts(of: dataLeftover(support)) == [
                "Application Support/Figma/Cache": .cache,
                "Application Support/Figma/Code Cache": .cache,
                "Application Support/Figma/Partitions/main/GPUCache": .cache,
                "Application Support/Figma/logs": .logs,
            ])
    }

    @Test func folderNamedCacheIsNotEnough() async throws {
        let tablePlus = try mac.addFolder("home/Library/Application Support/com.tinyapp.TablePlus")
        for file in ["Cache/Favorite/sum-users.sql", "CachedData/one", "ShaderCache/two", "Data/Favorite/sum.sql"] {
            try mac.addFile("home/Library/Application Support/com.tinyapp.TablePlus/\(file)")
        }

        #expect(await parts(of: dataLeftover(tablePlus)).isEmpty)
    }

    @Test(arguments: ["Cache/index-dir/x", "Cache/data_0", "GPUCache/x", "Code Cache/x", "Local Storage/x"])
    func browserTracesProveTheCache(trace: String) async throws {
        try mac.addFile("home/Library/Application Support/Figma/Cache/some-file")
        try mac.addFile("home/Library/Application Support/Figma/\(trace)")

        #expect(await parts(of: dataLeftover(support))["Application Support/Figma/Cache"] == .cache)
    }

    @Test func profileNamedLikeAnAppIsSearched() async throws {
        try mac.addFile("home/Library/Application Support/Figma/Partitions/binance.app/GPUCache/x")

        #expect(await parts(of: dataLeftover(support)).count == 1)
    }

    @Test(arguments: ["Tool.app/Contents", "Helper.framework/Versions", "steamapps/common/Game", "node_modules/pkg"])
    func programsInsideDataAreNotSearched(folder: String) async throws {
        try mac.addFile("home/Library/Application Support/Figma/\(folder)/GPUCache/x")
        try mac.addFile("home/Library/Application Support/Figma/\(folder)/Library/Caches/x")

        #expect(await parts(of: dataLeftover(support)).isEmpty)
    }

    @Test func containerKeepsItsCachesFolder() async throws {
        let container = try mac.addFolder("home/Library/Containers/ru.keepcoder.Telegram")
        try mac.addFile("home/Library/Containers/ru.keepcoder.Telegram/Data/Library/Caches/images/one")
        try mac.addFile("home/Library/Containers/ru.keepcoder.Telegram/Data/Caches/file")

        #expect(
            await parts(of: dataLeftover(container)) == [
                "Containers/ru.keepcoder.Telegram/Data/Library/Caches/images": .cache
            ])
    }

    @Test func staysAwayFromDocumentsAndLinks() async throws {
        let outside = try mac.addFolder("home/Projects/Cache").deletingLastPathComponent()
        try mac.addFile("home/Library/Application Support/Figma/Documents/Cache/file")
        try mac.addFile("home/Library/Application Support/Figma/one/two/three/four/five/six/Cache/file")
        try FileManager.default.createSymbolicLink(
            at: support.appending(path: "linked"), withDestinationURL: outside)
        try FileManager.default.createSymbolicLink(
            at: support.appending(path: "Cache"), withDestinationURL: outside)

        #expect(await parts(of: dataLeftover(support)).isEmpty)
    }

    @Test(arguments: [Certainty.possible, .shared])
    func doubtfulFoldersAreNotSearched(certainty: Certainty) async throws {
        try mac.addFile("home/Library/Application Support/Figma/Cache/file")

        #expect(await parts(of: dataLeftover(support, certainty)).isEmpty)
    }

    @Test func mediaIsFoundOnlyByAnExactRule() async throws {
        let group = try mac.addFolder("home/Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram")
        let account = "home/Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/stable/account-1/postbox"
        try mac.addFile("\(account)/media/photo")
        try mac.addFile("\(account)/db/db_sqlite")
        let rule = MediaRule(folderName: "6N38VWS5BX.ru.keepcoder.Telegram", path: "stable/account-*/postbox/media")

        #expect(await parts(of: dataLeftover(group)).isEmpty)
        #expect(
            await parts(of: dataLeftover(group), rules: [rule]) == [
                "Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/stable/account-1/postbox/media": .media
            ])
    }

    @Test(arguments: ["", "stable/", "appstore/"])
    func telegramMediaIsKnown(place: String) async throws {
        let name = "Group Containers/6N38VWS5BX.ru.keepcoder.Telegram"
        let account = "\(name)/\(place)account-1001"
        let folders = ["postbox/media", "postbox/db", "cached", "calls", "group-calls", "ai-assistant", "media"]
        for folder in folders {
            try mac.addFile("home/Library/\(account)/\(folder)/file")
        }

        let group = mac.homeLibrary.appending(path: name)

        #expect(
            await parts(of: dataLeftover(group), rules: MediaRule.verified) == ["\(account)/postbox/media": .media])
    }
}
