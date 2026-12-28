import Foundation

public struct RemovalHistory: Sendable {
    private let folder: URL
    private let restoreGuard: RestoreGuard

    public init(folder: URL, guard restoreGuard: RestoreGuard) {
        self.folder = folder
        self.restoreGuard = restoreGuard
    }

    @concurrent
    public func entries() async -> [HistoryEntry] {
        let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)

        return (files ?? [])
            .filter { $0.pathExtension == "json" }
            .compactMap(entry)
            .sorted { ($0.date, $0.id.path) > ($1.date, $1.id.path) }
    }

    private func entry(from file: URL) -> HistoryEntry? {
        guard let record = try? JournalRecord(contentsOf: file) else { return nil }

        let isCleaning = record.cleaning ?? (Self.bundlePath(in: record) == nil)
        let isInterrupted = record.finished.map { !$0 } ?? record.moved.isEmpty
        let moved = record.moved.map { item(from: $0, isCleaning: isCleaning) }

        return HistoryEntry(
            id: file, app: Self.app(of: record), date: record.date, isCleaning: isCleaning,
            isInterrupted: isInterrupted, items: moved + (isInterrupted ? Self.lostItems(in: record) : []))
    }

    /// iCleaner was stopped before it could write down where these files went.
    private static func lostItems(in record: JournalRecord) -> [HistoryItem] {
        let recorded = Set(record.moved.map(\.from))

        return record.planned
            .filter { !recorded.contains($0) }
            .map { URL(filePath: $0) }
            .filter { FolderInspector.presence(of: $0) == .missing }
            .map { HistoryItem(original: $0, category: .data, state: .unmarked) }
    }

    private func item(from saved: JournalRecord.Item, isCleaning: Bool) -> HistoryItem {
        let original = URL(filePath: saved.from)
        let (state, moved) = check(saved, original: original, isCleaning: isCleaning)

        return HistoryItem(original: original, category: saved.category ?? .data, state: state, moved: moved)
    }

    private func check(
        _ saved: JournalRecord.Item, original: URL, isCleaning: Bool
    ) -> (HistoryItem.State, MovedItem?) {
        if saved.returned == true { return (.returned, nil) }
        guard let place = saved.to else { return (.unmarked, nil) }
        let trashed = URL(filePath: place)

        switch FolderInspector.presence(of: trashed) {
        case .missing: return (.gone, nil)
        case .unknown: return (.noAccess, nil)
        case .present: break
        }

        guard let mark = saved.mark else { return (.unmarked, nil) }
        guard let identity = FileIdentity(of: trashed), mark.belongs(to: identity, at: trashed) else {
            return (.gone, nil)
        }

        guard mark.folder == FileIdentity.expectedFolder(of: original) else { return (.refused, nil) }

        let origin = MovedItem.Origin(identity: identity, mark: mark)
        let moved = MovedItem(
            original: original, trashed: trashed, isHeld: restoreGuard.isHeld(trashed), origin: origin)

        guard restoreGuard.allows(moved) else { return (.refused, nil) }
        let isFolderMissing = FolderInspector.presence(of: original.deletingLastPathComponent()) == .missing

        return isCleaning && isFolderMissing && restoreGuard.needsItsFolder(original)
            ? (.folderMissing, nil) : (.inTrash, moved)
    }

    /// Records of version 0.1 do not tell a removal from a cleaning, but only a removal starts with the app itself.
    private static func bundlePath(in record: JournalRecord) -> String? {
        record.planned.first.flatMap { $0.hasSuffix(".app") && !$0.contains("/Library/") ? $0 : nil }
    }

    private static func app(of record: JournalRecord) -> AppIdentity {
        let path = record.bundlePath ?? bundlePath(in: record) ?? "/Applications/\(record.app).app"

        return AppIdentity(
            bundleURL: URL(filePath: path), bundleIdentifier: record.bundleIdentifier, names: [record.app])
    }
}

extension FileMark {
    fileprivate func belongs(to identity: FileIdentity, at url: URL) -> Bool {
        guard let folder = FileIdentity.realFolder(of: url) else { return false }

        return identity.fileNumber == fileNumber && identity.owner == owner && Self.volume(at: folder) == volume
    }
}
