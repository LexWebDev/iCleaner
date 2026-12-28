import Foundation

/// Collects files of one removed app while folders are being searched.
struct OrphanDraft {
    let name: String
    private(set) var identifiers: Set<String> = []
    private(set) var files: [Leftover] = []

    init(name: String) {
        self.name = name
    }

    mutating func add(_ file: Leftover, identifier: String? = nil) {
        files.append(file)
        identifier.map { _ = identifiers.insert($0) }
    }

    func group(id: String) -> OrphanGroup {
        OrphanGroup(id: id, name: name, files: files)
    }
}
