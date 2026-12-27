import Foundation
import Observation

@Observable
final class DiskAccessModel {
    private(set) var hasAccess: Bool
    private(set) var isDismissed = false

    @ObservationIgnored private let probe: () -> Bool

    init(probe: @escaping () -> Bool = DiskAccessModel.canReadProtectedFile) {
        self.probe = probe
        hasAccess = probe()
    }

    var needsIntroduction: Bool { !hasAccess && !isDismissed }

    var needsWarning: Bool { !hasAccess && isDismissed }

    func dismiss() {
        isDismissed = true
    }

    func refresh() {
        hasAccess = probe()
    }

    /// macOS has no API for this question. These files are readable only with Full Disk Access.
    /// The one in the home folder is gone in macOS 27, so the system one is checked first.
    nonisolated static func canReadProtectedFile() -> Bool {
        let path = "Application Support/com.apple.TCC/TCC.db"

        return canRead(anyOf: [
            URL(filePath: "/Library").appending(path: path), .libraryDirectory.appending(path: path),
        ])
    }

    nonisolated static func canRead(anyOf files: [URL]) -> Bool {
        var wasRefused = false

        for file in files {
            let descriptor = open(file.path(percentEncoded: false), O_RDONLY)

            if descriptor >= 0 {
                close(descriptor)
                return true
            }

            wasRefused = wasRefused || errno != ENOENT
        }

        return !wasRefused
    }
}
