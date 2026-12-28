import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct OrphansModelTests {
    private final class Shelf {
        var groups = [TestOrphans.atlas, TestOrphans.spotify, TestOrphans.trae]
    }

    private let shelf = Shelf()

    private func model() -> OrphansModel {
        OrphansModel(
            search: { [shelf] in
                OrphanSearch(groups: shelf.groups, unreadable: [URL(filePath: "/closed")])
            },
            measure: fixedSizes(TestOrphans.sizes))
    }

    @Test func nothingIsTickedAtFirst() async {
        let model = model()
        await model.load().value

        #expect(model.unreadable == [URL(filePath: "/closed")])
        #expect(!model.isLoading)
        #expect(model.request() == nil)
        #expect(!model.groups.contains(where: model.isSelected))
    }

    @Test func biggestComeFirst() async {
        let model = model()
        await model.load().value

        #expect(model.groups.map(\.name) == ["Trae", "Atlas", "Spotify"])
        #expect(model.size(of: TestOrphans.spotify) == .known(3_004_000))
    }

    @Test func requestTakesOnlyTickedApps() async throws {
        let model = model()
        await model.load().value
        model.toggle(TestOrphans.trae)
        model.toggle(TestOrphans.atlas)
        model.toggle(TestOrphans.atlas)

        let request = try #require(model.request())

        #expect(request.orphans == [TestOrphans.trae])
        #expect(request.app.displayName == "Trae")
        #expect(request.mode == .clean)
        #expect(request.parts.map(\.url) == TestOrphans.trae.files.map(\.url))
        #expect(request.sizes[TestOrphans.trae.files[0].url] == 504_000_000)
        #expect(!request.hasSharedFiles)
        #expect(model.selectedSize == 504_000_000)
    }

    @Test func severalAppsShareOneTitle() async throws {
        let model = model()
        await model.load().value
        model.toggle(TestOrphans.trae)
        model.toggle(TestOrphans.spotify)

        let request = try #require(model.request())

        #expect(request.orphans.count == 2)
        #expect(!request.orphans.map(\.name).contains(request.app.displayName))
    }

    @Test func goneAppsLoseTheirTick() async {
        let model = model()
        await model.load().value
        model.toggle(TestOrphans.trae)
        model.toggle(TestOrphans.spotify)

        shelf.groups = [TestOrphans.spotify]
        await model.load().value

        #expect(model.request()?.orphans == [TestOrphans.spotify])
    }
}
