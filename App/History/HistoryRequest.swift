import Foundation
import iCleanerCore

extension RemovalRequest {
    /// Lets the usual result screen describe files returned from the history.
    init(_ entry: HistoryEntry, sizes: [URL: Int64]) {
        let files = entry.items.map { item in
            Leftover(url: item.original, certainty: .certain, reason: .dataFolder, category: item.category)
        }

        self.init(
            app: entry.app, mode: entry.isCleaning ? .clean : .remove, leftovers: files, parts: files.map(AppPart.init),
            sizes: sizes)
    }
}
