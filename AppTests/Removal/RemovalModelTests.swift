import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct RemovalModelTests {
    private final class Recorder {
        var performed: [RemovalRequest] = []
        var restored = 0
        var reloads = 0
        var restoreFailures: [URL: TrashError] = [:]
    }

    private struct FakeRunningApps: RunningApps {
        var isOpen = false
        var quitsWhenAsked = true
        var survivesForceQuit = false

        let forced = Counter()

        func isRunning(_ app: AppIdentity) async -> Bool {
            let isForced = await forced.value > 0
            return isOpen && (!isForced || survivesForceQuit)
        }
        func quit(_ app: AppIdentity, timeout: Duration) async -> Bool { quitsWhenAsked && timeout == .seconds(10) }
        func forceQuit(_ app: AppIdentity) async { await forced.increase() }
    }

    private actor Counter {
        private(set) var value = 0

        func increase() { value += 1 }
    }

    private static let cache = Leftover(
        url: URL(filePath: "/Users/me/Library/Caches/com.figma"), certainty: .certain, reason: .bundleIdentifier,
        category: .cache)
    private static let shared = Leftover(
        url: URL(filePath: "/Users/me/Library/Caches/shared"), certainty: .shared, reason: .nestedIdentifier,
        sharedWith: ["Zed", "FigJam"])
    private static let report = RemovalReport(
        moved: [MovedItem(original: cache.url, trashed: URL(filePath: "/Users/me/.Trash/com.figma"))])

    private let recorder = Recorder()

    private func model(
        _ runningApps: FakeRunningApps = FakeRunningApps(), report: RemovalReport = report,
        restartGrace: Duration = .seconds(10)
    ) -> RemovalModel {
        RemovalModel(
            runningApps: runningApps,
            perform: { [recorder] request in
                recorder.performed.append(request)
                return report
            },
            restore: { [recorder] _ in
                recorder.restored += 1
                return recorder.restoreFailures
            },
            reload: { [recorder] in recorder.reloads += 1 },
            restartGrace: restartGrace
        )
    }

    private func request(_ leftovers: [Leftover] = [cache], mode: PageMode = .remove) -> RemovalRequest {
        RemovalRequest(
            app: TestApps.figma, mode: mode, leftovers: leftovers, parts: leftovers.map(AppPart.init),
            sizes: [Self.cache.url: 500])
    }

    @Test func closedAppIsRemovedAtOnce() async {
        let model = model()

        await model.start(request())?.value

        #expect(model.state == .finished(Self.report))
        #expect(recorder.performed.count == 1)
        #expect(model.freedSize == 500)
    }

    @Test func sharedSelectionAsksFirst() async {
        let model = model()

        await model.start(request([Self.cache, Self.shared]))?.value
        #expect(model.state == .confirmShared(["FigJam", "Zed"]))
        #expect(recorder.performed.isEmpty)

        await model.confirm()?.value
        #expect(model.state == .finished(Self.report))
    }

    @Test(arguments: PageMode.allCases)
    func runningAppAsksToQuit(mode: PageMode) async {
        let model = model(FakeRunningApps(isOpen: true))

        await model.start(request(mode: mode))?.value
        #expect(model.state == .confirmQuit)
        #expect(recorder.performed.isEmpty)

        await model.confirm()?.value
        #expect(model.state == .finished(Self.report))
        #expect(recorder.performed.first?.mode == mode)
    }

    @Test func quitTimeoutOffersForceQuit() async {
        let model = model(FakeRunningApps(isOpen: true, quitsWhenAsked: false))

        await model.start(request())?.value
        await model.confirm()?.value
        #expect(model.state == .confirmForceQuit)
        #expect(recorder.performed.isEmpty)

        await model.confirm()?.value
        #expect(recorder.performed.count == 1)
    }

    @Test func appThatSurvivesForceQuitIsNotRemoved() async {
        let model = model(FakeRunningApps(isOpen: true, quitsWhenAsked: false, survivesForceQuit: true))

        await model.start(request())?.value
        await model.confirm()?.value
        await model.confirm()?.value

        #expect(model.state == .confirmForceQuit)
        #expect(recorder.performed.isEmpty)
    }

    @Test func onlyFilesInTheTrashAreCountedAsFreed() async {
        let lost = MovedItem(original: Self.shared.url, trashed: nil)
        let model = model(report: RemovalReport(moved: Self.report.moved + [lost]))
        let request = RemovalRequest(
            app: TestApps.figma, mode: .remove, leftovers: [], parts: [],
            sizes: [Self.cache.url: 500, Self.shared.url: 9_000])

        await model.start(request)?.value

        #expect(model.freedSize == 500)
        #expect(model.isFreedSizeExact)
    }

    @Test func unmeasuredFilesMakeTheSizeApproximate() async {
        let model = model()
        let request = RemovalRequest(app: TestApps.figma, mode: .remove, leftovers: [], parts: [], sizes: [:])

        await model.start(request)?.value

        #expect(!model.isFreedSizeExact)
    }

    @Test func cancelledRestoreCanBeRepeated() async {
        let model = model()
        await model.start(request())?.value
        recorder.restoreFailures = [Self.cache.url: .cancelled]

        await model.restore()?.value
        #expect(model.canRestore)

        recorder.restoreFailures = [:]
        await model.restore()?.value
        #expect(recorder.restored == 2)
        #expect(model.returnedURLs == [Self.cache.url])
        #expect(!model.canRestore)
    }

    @Test func emptiedTrashCannotBeRestoredAgain() async {
        let model = model()
        await model.start(request())?.value
        recorder.restoreFailures = [Self.cache.url: .notInTrash]

        await model.restore()?.value

        #expect(!model.canRestore)
    }

    @Test func quittingWaitsForTheWorkToEnd() async {
        let model = model()
        var quits = 0
        #expect(model.canQuitNow { quits += 1 })

        let task = model.start(request())
        #expect(!model.canQuitNow { quits += 1 })
        #expect(quits == 0)

        await task?.value
        #expect(quits == 1)
        #expect(recorder.performed.count == 1)
    }

    @Test func restartWaitsUntilTheResultIsClosed() async {
        let model = model()
        var restarts = 1
        let task = model.start(request())
        model.whenSettled { restarts += 1 }
        await task?.value
        #expect(model.canRestore)
        #expect(restarts == 1)

        await model.restore()?.value
        #expect(restarts == 1)

        model.dismiss()
        #expect(restarts == 2)
    }

    @Test func nothingStartsOnceTheAppIsRestarting() async {
        let model = model()

        model.whenSettled {}
        #expect(model.start(request()) == nil)
        #expect(model.state == .idle)
        #expect(recorder.performed.isEmpty)
    }

    @Test func workIsPossibleAgainIfTheRestartDidNotHappen() async {
        let model = model(restartGrace: .zero)

        model.whenSettled {}
        await model.start(request())?.value

        #expect(recorder.performed.count == 1)
    }

    @Test func nothingIsRemovedAfterCancel() async {
        let model = model(FakeRunningApps(isOpen: true))
        await model.start(request([Self.shared]))?.value

        model.cancel()
        await model.confirm()?.value

        #expect(model.state == .idle)
        #expect(recorder.performed.isEmpty)
    }

    @Test func finishedRemovalReloadsTheList() async {
        let model = model()

        await model.start(request())?.value

        #expect(recorder.reloads == 1)
    }

    @Test func secondClickDoesNotStartAnotherRemoval() async {
        let model = model()

        let first = model.start(request())
        let second = model.start(request())
        await first?.value
        await second?.value

        #expect(recorder.performed.count == 1)
    }

    @Test func restoreIsOfferedOnlyWhileResultIsOpen() async {
        let model = model()
        #expect(!model.canRestore)
        await model.start(request())?.value
        #expect(model.canRestore)

        await model.restore()?.value
        #expect(model.state == .restored(RestoreOutcome(returned: [Self.cache.url], failures: [:], remaining: [])))
        #expect(recorder.reloads == 2)
        #expect(!model.canRestore)

        model.dismiss()
        #expect(model.state == .idle)
        #expect(model.restore() == nil)
        #expect(recorder.restored == 1)
    }

    @Test func resultStaysWhileWorkIsGoingOn() async {
        let model = model()
        let task = model.start(request())

        model.dismiss()
        #expect(model.isWorking)

        await task?.value
        #expect(model.state == .finished(Self.report))
    }
}
