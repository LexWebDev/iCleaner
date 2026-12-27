import Foundation

public struct FootprintMeter: Sendable {
    private static let simultaneousApps = 3

    private let scanner: LeftoverScanner
    private let sizer = DirectorySizer()

    public init(scanner: LeftoverScanner) {
        self.scanner = scanner
    }

    public func footprints(of installed: InstalledApps) -> AsyncStream<MeasuredSize> {
        AsyncStream { continuation in
            let task = Task.detached(priority: .medium) {
                await withTaskGroup(of: MeasuredSize.self) { group in
                    var remaining = installed.listed.makeIterator()

                    for app in (0..<Self.simultaneousApps).compactMap({ _ in remaining.next() }) {
                        group.addTask { await footprint(of: app, installed: installed) }
                    }

                    for await footprint in group {
                        guard !Task.isCancelled else { break }
                        continuation.yield(footprint)

                        if let app = remaining.next() {
                            group.addTask { await self.footprint(of: app, installed: installed) }
                        }
                    }
                }
                continuation.finish()
            }

            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func footprint(of app: AppIdentity, installed: InstalledApps) async -> MeasuredSize {
        var tickedFiles: [URL] = []

        for await case .found(let leftover) in scanner.scan(app, installed: installed) where leftover.isPreselected {
            tickedFiles.append(leftover.url)
        }

        var total: Int64?
        for await measured in sizer.sizes(of: tickedFiles) {
            guard let bytes = measured.bytes else { continue }
            total = (total ?? 0) + bytes
        }

        return MeasuredSize(url: app.bundleURL, bytes: total)
    }
}
