import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct LeftoversModelTests {
    private static let application = Leftover(
        url: TestApps.figma.bundleURL, certainty: .certain, reason: .application, category: .application)
    private static let data = leftover("Application Support/Figma", .certain, .dataFolder)
    private static let beta = leftover("HTTPStorages/com.figma.DesktopBeta", .possible, .sameVendor)
    private static let shared = leftover("Caches/com.figma.shared", .shared, .nestedIdentifier, with: ["FigJam"])
    private static let everything = [application, data, beta, shared]

    private static func leftover(
        _ path: String, _ certainty: Certainty, _ reason: MatchReason, with apps: [String] = []
    ) -> Leftover {
        Leftover(
            url: URL(filePath: "/Users/me/Library/\(path)"), certainty: certainty, reason: reason, sharedWith: apps)
    }

    private func shownModel(
        events: [ScanEvent] = everything.map(ScanEvent.found),
        sizes: [URL: Int64] = [:],
        nested: [AppPart] = []
    ) async -> LeftoversModel {
        let model = LeftoversModel(
            scan: { _, _ in
                AsyncStream { continuation in
                    events.forEach { continuation.yield($0) }
                    continuation.finish()
                }
            },
            findParts: { leftover in nested.filter { $0.leftover == leftover } },
            measure: fixedSizes(sizes)
        )
        await model.show(TestApps.figma, installed: TestApps.installed).value

        return model
    }

    @Test func preselectsOnlyCertain() async {
        let model = await shownModel()

        #expect(model.selectedURLs == [Self.application.url, Self.data.url])
        #expect(!model.isScanning)
    }

    @Test func groupsByMeaningAndHidesEmptyGroups() async {
        let full = await shownModel()
        let short = await shownModel(events: [.found(Self.application)])

        #expect(full.groups.map(\.kind) == [.category(.application), .category(.data), .possible, .shared])
        #expect(full.groups.map(\.parts) == Self.everything.map { [AppPart($0)] })
        #expect(short.groups.map(\.kind) == [.category(.application)])
    }

    @Test func applicationRowCannotBeUnticked() async {
        let model = await shownModel()

        model.toggle(AppPart(Self.application))

        #expect(model.selectedURLs.contains(Self.application.url))
    }

    @Test func selectedSizeFollowsTicks() async {
        let sizes = [Self.application.url: Int64(100), Self.data.url: 1_000, Self.beta.url: 10_000]
        let model = await shownModel(sizes: sizes)
        #expect(model.selectedSize == 1_100)

        model.toggle(AppPart(Self.beta))
        #expect(model.selectedSize == 11_100)

        model.toggle(AppPart(Self.data))
        #expect(model.selectedSize == 10_100)
    }

    @Test func unknownSizeIsToldApartFromZeroAndFromPending() async {
        let model = await shownModel(sizes: [Self.application.url: 0])

        #expect(model.size(of: AppPart(Self.application)) == .known(0))
        #expect(model.size(of: AppPart(Self.data)) == .unknown)
        #expect(
            LeftoversModel(
                scan: { _, _ in AsyncStream { $0.finish() } }, findParts: { _ in [] }, measure: fixedSizes([:])
            ).size(of: AppPart(Self.data)) == .pending)
    }

    @Test func listsWhatWillBeRemoved() async {
        let model = await shownModel()
        #expect(model.selectedShared.isEmpty)

        model.toggle(AppPart(Self.shared))

        #expect(model.selectedShared == [Self.shared])
        #expect(model.selectedLeftovers == [Self.data, Self.shared])
    }

    @Test func biggestFilesGoFirstAfterTheApp() async {
        let small = Self.leftover("Caches/small", .certain, .bundleIdentifier)
        let big = Self.leftover("Group Containers/big", .certain, .bundleIdentifier)
        let model = await shownModel(
            events: [Self.application, small, Self.data, big].map(ScanEvent.found),
            sizes: [Self.application.url: 1, small.url: 10, big.url: 5_000]
        )

        #expect(model.groups.last?.parts.map(\.leftover) == [big, small, Self.data])
    }

    @Test func rowsStayInPlaceOnceTheUserStartsTicking() async {
        let (sizes, sizeFeed) = AsyncStream.makeStream(of: MeasuredSize.self)
        let events = [Self.application, Self.data, Self.beta].map(ScanEvent.found)
        let extra = Self.leftover("Group Containers/big", .certain, .bundleIdentifier)
        let model = LeftoversModel(
            scan: { _, _ in
                AsyncStream { continuation in
                    (events + [.found(extra)]).forEach { continuation.yield($0) }
                    continuation.finish()
                }
            },
            findParts: { _ in [] },
            measure: { _ in sizes }
        )
        let showing = model.show(TestApps.figma, installed: TestApps.installed)
        while model.isScanning { await Task.yield() }

        model.toggle(AppPart(Self.beta))
        sizeFeed.yield(MeasuredSize(url: extra.url, bytes: 9_000))
        sizeFeed.finish()
        await showing.value

        #expect(model.groups[1].parts.map(\.leftover) == [Self.data, extra])
    }

    @Test func remembersUnreadableFolders() async {
        let locked = URL(filePath: "/Users/me/Library/Cookies")
        let model = await shownModel(events: [.found(Self.application), .unreadable(locked)])

        #expect(model.unreadable == [locked])
    }

    @Test func switchingAppsDropsLateResults() async {
        let (slowStream, slowScan) = AsyncStream.makeStream(of: ScanEvent.self)
        let dockerApplication = Leftover(url: TestApps.docker.bundleURL, certainty: .certain, reason: .application)
        let model = LeftoversModel(
            scan: { app, _ in
                guard app == TestApps.docker else { return slowStream }

                return AsyncStream { continuation in
                    continuation.yield(.found(dockerApplication))
                    continuation.finish()
                }
            },
            findParts: { _ in [] },
            measure: fixedSizes([:])
        )

        let figmaScan = model.show(TestApps.figma, installed: TestApps.installed)
        let dockerScan = model.show(TestApps.docker, installed: TestApps.installed)
        slowScan.yield(.found(Self.data))
        slowScan.finish()
        await figmaScan.value
        await dockerScan.value

        #expect(model.app == TestApps.docker)
        #expect(model.groups.flatMap(\.parts) == [AppPart(dockerApplication)])
    }
}
