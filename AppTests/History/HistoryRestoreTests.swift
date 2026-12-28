import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct HistoryRestoreTests {
    private final class Recorder {
        var restored: [RemovalReport] = []
        var failures: [URL: TrashError] = [:]
        var reloads = 0
    }

    private struct NoRunningApps: RunningApps {
        func isRunning(_ app: AppIdentity) async -> Bool { false }
        func quit(_ app: AppIdentity, timeout: Duration) async -> Bool { true }
        func forceQuit(_ app: AppIdentity) async {}
    }

    private let recorder = Recorder()
    private let entry = TestHistory.entry([
        TestHistory.bundle, TestHistory.cache, TestHistory.item("/x", .data, .gone),
    ])

    private func model() -> RemovalModel {
        RemovalModel(
            runningApps: NoRunningApps(),
            perform: { _ in RemovalReport() },
            restore: { [recorder] report in
                recorder.restored.append(report)
                return recorder.failures
            },
            reload: { [recorder] in recorder.reloads += 1 }
        )
    }

    private func outcome(of model: RemovalModel) -> RestoreOutcome? {
        if case .restored(let outcome) = model.state { outcome } else { nil }
    }

    @Test func returnsEverythingThatIsLeft() async {
        let model = model()

        let task = model.restore(entry, sizes: [:])
        #expect(model.state == .working(.restoring))
        await task?.value

        #expect(recorder.restored.map(\.moved) == [entry.returnable])
        #expect(model.returnedURLs == [TestHistory.bundle.original, TestHistory.cache.original])
        #expect(model.request?.app == TestApps.figma)
        #expect(recorder.reloads == 1)
    }

    @Test func resultTellsWhatCouldNotBeReturned() async throws {
        let model = model()
        await model.restore(entry, sizes: [:])?.value
        let outcome = try #require(outcome(of: model))

        #expect(!outcome.isComplete)
        #expect(outcome.unavailable == [URL(filePath: "/x"): .gone])
    }

    @Test func repeatedReturnStillTellsWhatIsMissing() async throws {
        let model = model()
        recorder.failures = [TestHistory.cache.original: .cancelled]
        await model.restore(entry, sizes: [:])?.value

        recorder.failures = [:]
        await model.restore()?.value
        let outcome = try #require(outcome(of: model))

        #expect(outcome.returned.count == 2)
        #expect(!outcome.isComplete)
    }

    @Test func filesReturnedEarlierDoNotSpoilTheResult() async throws {
        let model = model()
        let entry = TestHistory.entry([TestHistory.cache, TestHistory.item("/y", .data, .returned)])
        await model.restore(entry, sizes: [:])?.value
        let outcome = try #require(outcome(of: model))

        #expect(outcome.isComplete)
    }

    @Test func failedPartCanBeRepeated() async {
        let model = model()
        recorder.failures = [TestHistory.cache.original: .cancelled]

        await model.restore(entry, sizes: [:])?.value

        #expect(model.canRestore)
        #expect(model.returnedURLs == [TestHistory.bundle.original])
    }

    @Test(arguments: [false, true])
    func summaryIsSortedByMeaning(isCleaning: Bool) async throws {
        let model = model()
        let sizes: [URL: Int64] = [TestHistory.data.original: 10, TestHistory.cache.original: 7]
        let entry = TestHistory.entry([TestHistory.data, TestHistory.cache], isCleaning: isCleaning)

        await model.restore(entry, sizes: sizes)?.value

        let request = try #require(model.request)
        #expect(
            MovedGroup.groups(of: model.returnedURLs, in: request) == [
                MovedGroup(category: .cache, bytes: 7), MovedGroup(category: .data, bytes: 10),
            ])
        #expect(request.mode == (isCleaning ? .clean : .remove))
    }

    @Test func nothingStartsWithoutFilesOrDuringOtherWork() async {
        let model = model()
        #expect(model.restore(TestHistory.entry([TestHistory.item("/x", .data, .gone)]), sizes: [:]) == nil)
        #expect(model.state == .idle)

        let first = model.restore(entry, sizes: [:])
        #expect(model.restore(entry, sizes: [:]) == nil)
        await first?.value

        #expect(recorder.restored.count == 1)
    }
}
