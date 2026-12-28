import Foundation
import iCleanerCore

enum TestHistory {
    static let bundle = item("/Applications/Figma.app", .application)
    static let cache = item("/Users/me/Library/Caches/com.figma.Desktop", .cache)
    static let data = item("/Users/me/Library/Application Support/Figma", .data)

    static func item(
        _ path: String, _ category: FileCategory, _ state: HistoryItem.State = .inTrash
    ) -> HistoryItem {
        let original = URL(filePath: path)
        let moved = MovedItem(original: original, trashed: trashed(original))

        return HistoryItem(
            original: original, category: category, state: state, moved: state == .inTrash ? moved : nil)
    }

    static func trashed(_ original: URL) -> URL {
        URL(filePath: "/Users/me/.Trash").appending(path: original.lastPathComponent)
    }

    static func entry(_ items: [HistoryItem], name: String = "figma", isCleaning: Bool = false) -> HistoryEntry {
        HistoryEntry(
            id: URL(filePath: "/Journal/\(name).json"), app: TestApps.figma,
            date: Date(timeIntervalSince1970: 1_798_000_000), isCleaning: isCleaning, items: items)
    }

    static var everyKind: [HistoryEntry] {
        [
            entry(of: "Figma", [.inTrash, .inTrash, .inTrash], hoursAgo: 0),
            entry(of: "Telegram", [.inTrash, .gone, .inTrash], hoursAgo: 11, isCleaning: true),
            entry(of: "Docker", [.returned, .returned], hoursAgo: 22),
            entry(of: "Zed", [.gone, .gone], hoursAgo: 33),
            entry(of: "Safari", [.unmarked], hoursAgo: 44),
            entry(of: "Google Chrome", [.noAccess], hoursAgo: 55, isCleaning: true),
        ]
    }

    /// Files stay where they are, so that snapshots show real icons and sizes.
    private static func entry(
        of name: String, _ states: [HistoryItem.State], hoursAgo: Double, isCleaning: Bool = false
    ) -> HistoryEntry {
        let bundle = URL(filePath: "/Applications/\(name).app")
        let items = states.enumerated().map { index, state in
            let original = index == 0 ? bundle : URL(filePath: "/x/\(index)")
            let moved = state == .inTrash ? MovedItem(original: original, trashed: original) : nil

            return HistoryItem(original: original, category: .data, state: state, moved: moved)
        }

        return HistoryEntry(
            id: URL(filePath: "/Journal/\(name).json"),
            app: AppIdentity(bundleURL: bundle, bundleIdentifier: "org.example.app", names: [name]),
            date: .now.addingTimeInterval(-3_600 * hoursAgo), isCleaning: isCleaning, items: items)
    }
}
