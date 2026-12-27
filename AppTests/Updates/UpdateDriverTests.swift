import Foundation
import Sparkle
import Testing

@testable import iCleaner

@MainActor
struct UpdateDriverTests {
    private let model = UpdateModel(isInstalled: true, whenSettled: { $0() })

    @Test func updateWaitsForTheButton() {
        let driver = UpdateDriver(model: model)
        var choices: [SPUUserUpdateChoice] = []

        driver.offer(SUAppcastItem.empty()) { choices.append($0) }
        guard case .available = model.phase else {
            Issue.record("Expected an offer, got \(model.phase)")
            return
        }
        #expect(choices.isEmpty)

        model.install()
        #expect(choices == [.install])
    }

    @Test func restartWaitsForFiles() {
        var settled: (() -> Void)?
        let busyModel = UpdateModel(isInstalled: true, whenSettled: { settled = $0 })
        let driver = UpdateDriver(model: busyModel)
        var choices: [SPUUserUpdateChoice] = []

        driver.showReady(toInstallAndRelaunch: { choices.append($0) })
        #expect(choices.isEmpty)

        settled?()
        #expect(choices == [.install])
    }

    @Test func downloadIsShownInParts() {
        let driver = UpdateDriver(model: model)

        driver.showDownloadInitiated(cancellation: {})
        driver.showDownloadDidReceiveExpectedContentLength(1000)
        driver.showDownloadDidReceiveData(ofLength: 400)
        #expect(model.phase == .downloading(0.4))

        driver.showDownloadDidStartExtractingUpdate()
        #expect(model.phase == .installing)
    }

    @Test func errorIsAcknowledgedAndStays() {
        let driver = UpdateDriver(model: model)
        var acknowledged = false

        driver.showUpdaterError(CocoaError(.fileNoSuchFile), acknowledgement: { acknowledged = true })
        driver.dismissUpdateInstallation()

        #expect(acknowledged)
        #expect(model.phase == .failed(CocoaError(.fileNoSuchFile).localizedDescription))
    }

    @Test func oldSystemIsNotCalledTheLatestVersion() {
        let driver = UpdateDriver(model: model)
        let error = NSError(
            domain: SUSparkleErrorDomain, code: 1001,
            userInfo: [
                NSLocalizedDescriptionKey: "Нужна macOS новее",
                SPUNoUpdateFoundReasonKey: SPUNoUpdateFoundReason.systemIsTooOld.rawValue,
            ])

        driver.showUpdateNotFoundWithError(error, acknowledgement: {})

        #expect(model.phase == .failed("Нужна macOS новее"))
    }

    @Test func emptyAnswerMeansTheLatestVersion() {
        let driver = UpdateDriver(model: model)
        var acknowledged = false

        driver.showUpdateNotFoundWithError(CocoaError(.featureUnsupported), acknowledgement: { acknowledged = true })
        driver.dismissUpdateInstallation()

        #expect(acknowledged)
        #expect(model.phase == .upToDate)
    }
}
