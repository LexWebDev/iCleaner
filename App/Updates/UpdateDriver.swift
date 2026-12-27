import Foundation
import Sparkle

final class UpdateDriver: NSObject {
    private weak var model: UpdateModel?
    private lazy var updater = SPUUpdater(
        hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: self)

    init(model: UpdateModel) {
        self.model = model
    }

    func offer(_ item: SUAppcastItem, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        guard !item.isInformationOnlyUpdate else {
            reply(.dismiss)
            return
        }
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        let changes = ReleaseNotes.text(from: item.itemDescription, language: language)

        model?.found(NewVersion(number: item.displayVersionString, changes: changes)) { reply(.install) }
    }
}

extension UpdateDriver: UpdateSource {
    var checksAutomatically: Bool {
        get { updater.automaticallyChecksForUpdates }
        set { updater.automaticallyChecksForUpdates = newValue }
    }

    var isBusy: Bool { updater.sessionInProgress }

    func start() throws {
        try updater.start()

        if updater.automaticallyChecksForUpdates {
            updater.checkForUpdatesInBackground()
        }
    }

    func check() {
        updater.checkForUpdates()
    }
}

extension UpdateDriver: SPUUpdaterDelegate {
    func updater(
        _ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?
    ) {
        Task { model?.sourceIsFree() }
    }
}

extension UpdateDriver: SPUUserDriver {
    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        model?.checkStarted()
    }

    func showUpdateFound(
        with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        offer(appcastItem, reply: reply)
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        // The same answer comes when a newer version exists but does not run on this Mac.
        let code = ((error as NSError).userInfo[SPUNoUpdateFoundReasonKey] as? NSNumber)?.int32Value
        let reason = code.flatMap(SPUNoUpdateFoundReason.init(rawValue:))

        switch reason {
        case .systemIsTooOld, .hardwareDoesNotSupportARM64: model?.failed(error.localizedDescription)
        default: model?.notFound()
        }
        acknowledgement()
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        model?.failed(error.localizedDescription)
        acknowledgement()
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        model?.downloadStarted()
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        model?.expects(bytes: expectedContentLength)
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        model?.received(bytes: length)
    }

    func showDownloadDidStartExtractingUpdate() {
        model?.installing()
    }

    func showExtractionReceivedProgress(_ progress: Double) {}

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        model?.ready { reply(.install) }
    }

    func showInstallingUpdate(
        withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void
    ) {
        model?.installing()
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        acknowledgement()
    }

    func dismissUpdateInstallation() {
        model?.sessionEnded()
    }
}
