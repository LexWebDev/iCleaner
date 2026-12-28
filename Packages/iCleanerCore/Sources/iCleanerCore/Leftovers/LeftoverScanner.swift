import Foundation

public enum ScanEvent: Sendable, Equatable {
    case found(Leftover)
    case unreadable(URL)
}

public struct LeftoverScanner: Sendable {
    private let locations: SearchLocations

    public init(locations: SearchLocations) {
        self.locations = locations
    }

    public func scan(_ target: AppIdentity, installed: InstalledApps) -> AsyncStream<ScanEvent> {
        AsyncStream { continuation in
            let task = Task.detached(priority: .userInitiated) {
                let pass = ScanPass(target: target, installed: installed, locations: locations)
                pass.run { continuation.yield($0) }
                continuation.finish()
            }

            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

private struct ScanPass {
    private static let vendorFolderKinds: Set<LocationKind> = [.applicationSupport, .caches, .logs]

    let target: AppIdentity
    let installed: InstalledApps
    let locations: SearchLocations
    private let rules: OwnershipRules

    init(target: AppIdentity, installed: InstalledApps, locations: SearchLocations) {
        self.target = target
        self.installed = installed
        self.locations = locations
        rules = OwnershipRules(target: target, installed: installed)
    }

    func run(report: (ScanEvent) -> Void) {
        let application = Leftover(
            url: target.bundleURL, certainty: .certain, reason: .application, category: .application)
        report(.found(application))

        for location in locations.all where !Task.isCancelled {
            scan(location, report: report)
        }

        scanDotPaths(report: report)
        scanUpdaterFolders(report: report)
        scanMozillaUpdates(report: report)
        offerWebApps(report: report)
    }

    private func scan(_ location: SearchLocation, report: (ScanEvent) -> Void) {
        for item in readableContents(of: location.url, report: report) where !Task.isCancelled {
            let key = FolderInspector.key(for: item, in: location.kind)

            if let verdict = rules.verdict(for: key, in: location.kind) {
                report(.found(leftover(at: item, verdict: verdict, kind: location.kind)))
            } else if Self.vendorFolderKinds.contains(location.kind), rules.isVendorFolder(key) {
                scanVendorFolder(item, vendor: key, kind: location.kind, report: report)
            }
        }
    }

    private func scanVendorFolder(
        _ folder: URL, vendor: ItemKey, kind: LocationKind, report: (ScanEvent) -> Void
    ) {
        guard !FolderInspector.isSymbolicLink(folder) else { return }

        for child in readableContents(of: folder, report: report) {
            let key = ItemKey(fileName: child.lastPathComponent)

            if let verdict = rules.verdict(forChild: key, ofVendorFolder: vendor) {
                report(.found(leftover(at: child, verdict: verdict, kind: kind)))
            }
        }
    }

    private func scanDotPaths(report: (ScanEvent) -> Void) {
        var seenFileNumbers: Set<UInt64> = []

        for path in locations.exactPaths(of: target) {
            guard case .present(let fileNumber) = FolderInspector.presence(of: path),
                seenFileNumbers.insert(fileNumber).inserted,
                let verdict = rules.verdict(for: ItemKey(fileName: path.lastPathComponent), in: .homeDotfiles)
            else { continue }

            report(.found(leftover(at: path, verdict: verdict, kind: .homeDotfiles)))
        }
    }

    private func scanUpdaterFolders(report: (ScanEvent) -> Void) {
        guard let name = target.updaterFolderName else { return }
        let otherOwners = installed.all
            .filter { $0.bundleURL != target.bundleURL && $0.updaterFolderName == name }
            .map(\.displayName)

        for folder in locations.updaterFolders(named: name) where FolderInspector.presence(of: folder) != .missing {
            let leftover = Leftover(
                url: folder, certainty: otherOwners.isEmpty ? .certain : .shared, reason: .updaterFolder,
                sharedWith: otherOwners, category: .cache)
            report(.found(leftover))
        }
    }

    private func scanMozillaUpdates(report: (ScanEvent) -> Void) {
        let folder = locations.mozillaUpdates(of: target)
        guard FolderInspector.presence(of: folder) != .missing,
            !FolderInspector.leadsThroughLink(folder, below: locations.homeLibrary)
        else { return }

        report(.found(Leftover(url: folder, certainty: .certain, reason: .updaterFolder, category: .cache)))
    }

    private func offerWebApps(report: (ScanEvent) -> Void) {
        guard target.bundleIdentifier == "com.google.Chrome" else { return }

        for webApp in installed.chromeWebApps where FolderInspector.presence(of: webApp) != .missing {
            report(.found(Leftover(url: webApp, certainty: .possible, reason: .chromeWebApp)))
        }
    }

    private func leftover(at url: URL, verdict: RuleVerdict, kind: LocationKind) -> Leftover {
        Leftover(
            url: url,
            certainty: verdict.certainty,
            reason: verdict.reason,
            sharedWith: verdict.sharedWith,
            mayContainDocuments: FolderInspector.mayContainDocuments(url, in: kind),
            category: kind.category
        )
    }

    private func readableContents(of folder: URL, report: (ScanEvent) -> Void) -> [URL] {
        guard FolderInspector.presence(of: folder) != .missing else { return [] }

        do {
            return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        } catch {
            report(.unreadable(folder))

            return []
        }
    }
}
