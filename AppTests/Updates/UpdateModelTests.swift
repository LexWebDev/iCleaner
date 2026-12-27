import Foundation
import Testing

@testable import iCleaner

@MainActor
struct UpdateModelTests {
    private final class FakeSource: UpdateSource {
        var choiceWrites = 0
        var checksAutomatically = false {
            didSet { choiceWrites += 1 }
        }
        var starts = 0
        var checks = 0
        var startError: (any Error)?
        var isBusy = false

        func start() throws {
            starts += 1
            if let startError { throw startError }
        }

        func check() { checks += 1 }
    }

    private let version = NewVersion(number: "0.2.0", changes: "Быстрее")

    private func model(isInstalled: Bool = true) -> UpdateModel {
        UpdateModel(isInstalled: isInstalled, whenSettled: { action in action() })
    }

    @Test func installsOnlyAfterTheButton() {
        let updates = model()
        var installs = 0

        updates.found(version) { installs += 1 }
        #expect(updates.phase == .available(version))
        #expect(installs == 0)

        updates.install()
        updates.install()
        #expect(installs == 1)
    }

    @Test func progressGrowsAndNeverPassesOne() {
        let updates = model()

        updates.downloadStarted()
        updates.expects(bytes: 200)
        updates.received(bytes: 50)
        #expect(updates.phase == .downloading(0.25))

        updates.received(bytes: 300)
        #expect(updates.phase == .downloading(1))
    }

    @Test func secondDownloadStartsFromZero() {
        let updates = model()
        updates.downloadStarted()
        updates.expects(bytes: 100)
        updates.received(bytes: 100)

        updates.downloadStarted()
        #expect(updates.phase == .downloading(nil))

        updates.expects(bytes: 100)
        updates.received(bytes: 10)
        #expect(updates.phase == .downloading(0.1))
    }

    @Test func progressIsUnknownWithoutSize() {
        let updates = model()

        updates.downloadStarted()
        updates.expects(bytes: 0)
        updates.received(bytes: 50)

        #expect(updates.phase == .downloading(nil))
    }

    @Test func restartWaitsUntilFilesAreSettled() {
        var settled: (() -> Void)?
        let updates = UpdateModel(isInstalled: true, whenSettled: { action in settled = action })
        var restarts = 0

        updates.ready { restarts += 1 }
        #expect(updates.phase == .waiting)
        #expect(restarts == 0)

        settled?()
        #expect(updates.phase == .installing)
        #expect(restarts == 1)
    }

    @Test func messagesStayAfterTheSessionEnds() {
        let updates = model()

        updates.failed("Нет сети")
        updates.sessionEnded()
        #expect(updates.phase == .failed("Нет сети"))

        updates.notFound()
        updates.sessionEnded()
        #expect(updates.phase == .upToDate)

        updates.dismiss()
        #expect(updates.phase == .idle)
    }

    @Test func sessionEndClearsWorkInProgress() {
        let updates = model()

        updates.found(version) {}
        updates.sessionEnded()
        #expect(updates.phase == .idle)

        updates.downloadStarted()
        updates.sessionEnded()
        #expect(updates.phase == .idle)
    }

    @Test func misplacedCopyNeverStartsTheSource() {
        let updates = model(isInstalled: false)
        let source = FakeSource()

        updates.connect(to: source)
        updates.check()

        #expect(updates.phase == .misplaced)
        #expect(source.starts == 0)
        #expect(source.checks == 0)
    }

    @Test func installedCopyStartsAndChecks() {
        let updates = model()
        let source = FakeSource()

        updates.connect(to: source)
        #expect(updates.phase == .idle)
        #expect(source.starts == 1)
        #expect(!updates.checksAutomatically)
        #expect(source.choiceWrites == 0)

        updates.check()
        #expect(source.checks == 1)

        updates.checksAutomatically = true
        #expect(source.checksAutomatically)
    }

    @Test func pressDuringTheSilentCheckIsAnswered() {
        let updates = model()
        let source = FakeSource()
        updates.connect(to: source)
        source.isBusy = true

        updates.check()
        #expect(updates.phase == .checking)
        #expect(source.checks == 0)

        updates.sessionEnded()
        #expect(updates.phase == .checking)
        source.isBusy = false
        updates.sourceIsFree()
        #expect(source.checks == 1)

        updates.sourceIsFree()
        #expect(source.checks == 1)
    }

    @Test func updateFoundByTheSilentCheckAnswersThePress() {
        let updates = model()
        let source = FakeSource()
        updates.connect(to: source)
        source.isBusy = true
        updates.check()

        updates.found(version) {}
        #expect(updates.phase == .available(version))

        source.isBusy = false
        updates.sessionEnded()
        updates.sourceIsFree()
        #expect(source.checks == 0)
        #expect(updates.phase == .idle)
    }

    @Test func failedUpdateDoesNotReturnAfterTheResultIsClosed() {
        var settled: (() -> Void)?
        let updates = UpdateModel(isInstalled: true, whenSettled: { settled = $0 })
        var restarts = 0
        updates.ready { restarts += 1 }

        updates.failed("Установщик остановился")
        updates.sessionEnded()
        settled?()

        #expect(updates.phase == .failed("Установщик остановился"))
        #expect(restarts == 0)
    }

    @Test func onlyWorkOnAnUpdateBlocksRestart() {
        let updates = model()
        #expect(!updates.isInstallingUpdate)

        updates.found(version) {}
        #expect(!updates.isInstallingUpdate)

        updates.downloadStarted()
        #expect(updates.isInstallingUpdate)
        updates.installing()
        #expect(updates.isInstallingUpdate)
    }

    @Test func brokenSourceIsReportedOnlyWhenAsked() {
        let updates = model()
        let source = FakeSource()
        source.startError = CocoaError(.fileNoSuchFile)

        updates.connect(to: source)
        #expect(updates.phase == .idle)

        updates.check()
        #expect(source.checks == 0)
        guard case .failed = updates.phase else {
            Issue.record("Expected a failure, got \(updates.phase)")
            return
        }
    }
}
