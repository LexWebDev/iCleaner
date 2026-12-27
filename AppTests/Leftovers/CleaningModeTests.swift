import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct CleaningModeTests {
    private static let library = URL(filePath: "/Users/me/Library")
    private static let application = Leftover(
        url: TestApps.figma.bundleURL, certainty: .certain, reason: .application, category: .application)
    private static let data = Leftover(
        url: library.appending(path: "Application Support/Figma"), certainty: .certain, reason: .dataFolder)
    private static let settings = Leftover(
        url: library.appending(path: "Preferences/com.figma.plist"), certainty: .certain, reason: .bundleIdentifier)
    private static let documents = Leftover(
        url: library.appending(path: "Containers/com.figma"), certainty: .certain, reason: .bundleIdentifier,
        mayContainDocuments: true)
    private static let caches = Leftover(
        url: library.appending(path: "Caches/com.figma"), certainty: .certain, reason: .bundleIdentifier,
        category: .cache)
    private static let possible = Leftover(
        url: library.appending(path: "Caches/figma-beta"), certainty: .possible, reason: .sameVendor, category: .cache)
    private static let innerCache = AppPart(
        url: data.url.appending(path: "Cache"), category: .cache, leftover: data)
    private static let media = AppPart(url: data.url.appending(path: "media"), category: .media, leftover: data)

    private func shownModel(_ leftovers: [Leftover]? = nil) async -> LeftoversModel {
        let found = leftovers ?? [Self.application, Self.data, Self.settings, Self.caches, Self.possible]
        let model = LeftoversModel(
            scan: { _, _ in
                AsyncStream { continuation in
                    found.forEach { continuation.yield(.found($0)) }
                    continuation.finish()
                }
            },
            findParts: { $0 == Self.data ? [Self.innerCache, Self.media] : [] },
            measure: fixedSizes([
                Self.application.url: 1, Self.data.url: 1_000, Self.settings.url: 10, Self.caches.url: 50,
                Self.possible.url: 7, Self.innerCache.url: 300, Self.media.url: 600, Self.documents.url: 5,
            ])
        )
        await model.show(TestApps.figma, installed: TestApps.installed).value

        return model
    }

    private func group(_ kind: FileGroup.Kind, in model: LeftoversModel) throws -> FileGroup {
        try #require(model.groups.first { $0.kind == kind })
    }

    @Test func onlyCacheIsTickedAndDataIsNotOffered() async {
        let model = await shownModel()

        model.mode = .clean

        #expect(model.groups.map(\.kind) == [.category(.cache), .category(.media)])
        #expect(Set(model.selectedParts) == [AppPart(Self.caches), Self.innerCache])
        #expect(model.selectedSize == 350)
    }

    @Test func groupSizesAreTheSameInBothModes() async throws {
        let model = await shownModel()

        #expect(model.size(of: try group(.category(.cache), in: model)) == .known(350))
        #expect(model.size(of: try group(.category(.media), in: model)) == .known(600))
        #expect(model.size(of: try group(.category(.data), in: model)) == .known(110))
        #expect(model.selectedSize == 1_061)

        model.mode = .clean
        #expect(model.size(of: try group(.category(.cache), in: model)) == .known(350))
    }

    @Test func nestedPartsFollowTheirFolderDuringRemoval() async {
        let model = await shownModel()
        #expect(model.isSelected(Self.innerCache))
        #expect(!model.canToggle(Self.innerCache))

        model.toggle(Self.innerCache)
        #expect(model.isSelected(Self.innerCache))

        model.toggle(AppPart(Self.data))
        #expect(!model.isSelected(Self.innerCache))
    }

    @Test func mediaIsTickedByHand() async throws {
        let model = await shownModel()
        model.mode = .clean

        model.toggle(try group(.category(.media), in: model))

        #expect(model.selectedParts.contains(Self.media))
        #expect(model.selectedSize == 950)
    }

    @Test func groupTickCoversItsFiles() async throws {
        let model = await shownModel()
        let data = try group(.category(.data), in: model)
        #expect(model.tick(of: data) == .on)

        model.toggle(AppPart(Self.settings))
        #expect(model.tick(of: data) == .mixed)

        model.toggle(data)
        #expect(model.tick(of: data) == .on)

        model.toggle(data)
        #expect(model.tick(of: data) == .off)
        #expect(model.selectedLeftovers == [Self.caches])
    }

    @Test func groupTickLeavesFilesWithDocumentsAlone() async throws {
        let model = await shownModel([Self.application, Self.settings, Self.documents])
        let data = try group(.category(.data), in: model)
        #expect(model.tick(of: data) == .mixed)

        model.toggle(data)
        model.toggle(data)

        #expect(!model.isSelected(AppPart(Self.documents)))
        #expect(model.isSelected(AppPart(Self.settings)))
    }

    @Test func modesKeepTheirOwnTicks() async {
        let model = await shownModel()
        model.mode = .clean
        model.toggle(AppPart(Self.caches))

        model.mode = .remove

        #expect(model.isSelected(AppPart(Self.caches)))
    }

    @Test func newAppStartsWithRemoval() async {
        let model = await shownModel()
        model.mode = .clean

        await model.show(TestApps.docker, installed: TestApps.installed).value

        #expect(model.mode == .remove)
    }
}
