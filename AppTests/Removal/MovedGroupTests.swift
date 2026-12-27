import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct MovedGroupTests {
    private let data = Leftover(
        url: URL(filePath: "/Users/me/Library/Application Support/Figma"), certainty: .certain, reason: .dataFolder)
    private let cache = Leftover(
        url: URL(filePath: "/Users/me/Library/Caches/com.figma"), certainty: .certain, reason: .bundleIdentifier,
        category: .cache)

    private func request(mode: PageMode = .remove) -> RemovalRequest {
        let nested = AppPart(url: data.url.appending(path: "GPUCache"), category: .cache, leftover: data)

        return RemovalRequest(
            app: TestApps.figma, mode: mode, leftovers: [data, cache], parts: [AppPart(cache), nested],
            nestedParts: [nested],
            sizes: [TestApps.figma.bundleURL: 300, data.url: 1_000, nested.url: 400, cache.url: 50])
    }

    @Test func nestedCachesAreCountedAsCaches() {
        let groups = MovedGroup.groups(of: [TestApps.figma.bundleURL, data.url, cache.url], in: request())

        #expect(
            groups == [
                MovedGroup(category: .application, bytes: 300), MovedGroup(category: .cache, bytes: 450),
                MovedGroup(category: .data, bytes: 600),
            ])
    }

    @Test func onlyMovedFilesAreListed() {
        let groups = MovedGroup.groups(of: [cache.url], in: request())

        #expect(groups == [MovedGroup(category: .cache, bytes: 50)])
    }

    @Test func cleanedPartsKeepTheirMeaning() {
        let gpuCache = data.url.appending(path: "GPUCache")
        let groups = MovedGroup.groups(of: [gpuCache], in: request(mode: .clean))

        #expect(groups == [MovedGroup(category: .cache, bytes: 400)])
    }

    @Test func unmeasuredGroupHasNoNumber() {
        let request = RemovalRequest(app: TestApps.figma, mode: .remove, leftovers: [cache], parts: [], sizes: [:])

        #expect(MovedGroup.groups(of: [cache.url], in: request) == [MovedGroup(category: .cache, bytes: nil)])
    }
}
