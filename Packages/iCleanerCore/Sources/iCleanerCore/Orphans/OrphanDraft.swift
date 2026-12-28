import Foundation

/// Collects files of one removed app while folders are being searched.
struct OrphanDraft {
    let name: String
    private(set) var identifiers: Set<String> = []
    private(set) var files: [Leftover] = []
    private(set) var isAlive = false

    init(name: String) {
        self.name = name
    }

    mutating func add(_ file: Leftover, identifier: String? = nil, isAlive: Bool = false) {
        files.append(file)
        self.isAlive = self.isAlive || isAlive
        identifier.map { _ = identifiers.insert($0) }
    }

    func group(id: String) -> OrphanGroup {
        let dates = files.compactMap { file in
            try? file.url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        }

        return OrphanGroup(id: id, name: name, files: files, modified: dates.max())
    }
}
