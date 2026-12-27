import Foundation
import Observation

struct NewVersion: Equatable {
    let number: String
    let changes: String
}

enum UpdatePhase: Equatable {
    case idle
    case misplaced
    case checking
    case available(NewVersion)
    case downloading(Double?)
    case waiting
    case installing
    case upToDate
    case failed(String)
}

protocol UpdateSource: AnyObject {
    var checksAutomatically: Bool { get set }
    var isBusy: Bool { get }

    func start() throws
    func check()
}

@Observable
final class UpdateModel {
    private(set) var phase: UpdatePhase

    var checksAutomatically = true {
        didSet { source?.checksAutomatically = checksAutomatically }
    }

    @ObservationIgnored private let whenSettled: (@escaping () -> Void) -> Void
    @ObservationIgnored private var source: (any UpdateSource)?
    @ObservationIgnored private var startFailure: String?
    @ObservationIgnored private var checkWhenFree = false
    @ObservationIgnored private var acceptUpdate: (() -> Void)?
    @ObservationIgnored private var expectedBytes: UInt64 = 0
    @ObservationIgnored private var receivedBytes: UInt64 = 0

    init(isInstalled: Bool, whenSettled: @escaping (@escaping () -> Void) -> Void) {
        phase = isInstalled ? .idle : .misplaced
        self.whenSettled = whenSettled
    }

    func connect(to newSource: any UpdateSource) {
        guard phase != .misplaced, source == nil else { return }

        checksAutomatically = newSource.checksAutomatically
        source = newSource

        do {
            try newSource.start()
        } catch {
            startFailure = error.localizedDescription
        }
    }

    func check() {
        guard phase != .misplaced else { return }

        if let startFailure {
            phase = .failed(startFailure)
        } else if let source, source.isBusy, isPhaseReplaceable {
            checkWhenFree = true
            phase = .checking
        } else {
            source?.check()
        }
    }

    var isInstallingUpdate: Bool {
        switch phase {
        case .downloading, .waiting, .installing: true
        default: false
        }
    }

    private var isPhaseReplaceable: Bool {
        switch phase {
        case .idle, .upToDate, .failed: true
        default: false
        }
    }

    func install() {
        let accept = acceptUpdate
        acceptUpdate = nil

        accept?()
    }

    func dismiss() {
        switch phase {
        case .upToDate, .failed: phase = .idle
        default: break
        }
    }
}

extension UpdateModel {
    func checkStarted() {
        phase = .checking
    }

    func found(_ version: NewVersion, install: @escaping () -> Void) {
        checkWhenFree = false
        acceptUpdate = install
        phase = .available(version)
    }

    func downloadStarted() {
        expectedBytes = 0
        receivedBytes = 0
        phase = .downloading(nil)
    }

    func expects(bytes: UInt64) {
        expectedBytes = bytes
    }

    func received(bytes: UInt64) {
        receivedBytes += bytes
        guard expectedBytes > 0 else { return }

        phase = .downloading(min(1, Double(receivedBytes) / Double(expectedBytes)))
    }

    func installing() {
        phase = .installing
    }

    func ready(restart: @escaping () -> Void) {
        phase = .waiting

        whenSettled { [weak self] in
            guard let self, phase == .waiting else { return }

            phase = .installing
            restart()
        }
    }

    func notFound() {
        phase = .upToDate
    }

    func failed(_ reason: String) {
        phase = .failed(reason)
    }

    /// The source ends its session right after an error or an empty answer, and the person has to see them.
    func sessionEnded() {
        acceptUpdate = nil

        switch phase {
        case .misplaced, .upToDate, .failed: break
        case .checking where checkWhenFree: break
        default: phase = .idle
        }
    }

    func sourceIsFree() {
        guard checkWhenFree else { return }
        checkWhenFree = false

        source?.check()
    }
}
