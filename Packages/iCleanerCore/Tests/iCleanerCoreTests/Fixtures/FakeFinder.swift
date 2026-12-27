import Foundation

@testable import iCleanerCore

actor FakeFinder: FinderScripting {
    enum Mood { case works, cancelsSilently, refusesAutomation, erases }

    private(set) var moved: [[URL]] = []
    private(set) var deleted: [[URL]] = []
    private let trashFolder: URL
    private let moveMood: Mood
    private let deleteMood: Mood
    private var beforeMoving: (@Sendable () -> Void)?

    init(trashFolder: URL, move: Mood = .works, delete: Mood = .works) {
        self.trashFolder = trashFolder
        moveMood = move
        deleteMood = delete
    }

    func interfere(_ action: @escaping @Sendable () -> Void) {
        beforeMoving = action
    }

    func move(_ urls: [URL], to folder: URL) async throws(TrashError) {
        moved.append(urls)
        try Self.check(moveMood)
        beforeMoving?()
        guard moveMood == .works else { return }

        for url in urls {
            try? FileManager.default.moveItem(at: url, to: folder.appending(path: url.lastPathComponent))
        }
        try? Data().write(to: folder.appending(path: ".DS_Store"))
    }

    func delete(_ urls: [URL]) async throws(TrashError) -> [URL?] {
        deleted.append(urls)
        try Self.check(deleteMood)
        if deleteMood == .erases {
            urls.forEach { try? FileManager.default.removeItem(at: $0) }
        }
        guard deleteMood == .works else { return urls.map { _ in nil } }

        return urls.map { try? moveToFolder(trashFolder, item: $0) }
    }

    private static func check(_ mood: Mood) throws(TrashError) {
        if mood == .refusesAutomation { throw .automationDenied }
    }
}

@discardableResult
func moveToFolder(_ folder: URL, item: URL) throws -> URL {
    var destination = folder.appending(path: item.lastPathComponent)
    if FolderInspector.presence(of: destination) != .missing {
        destination = folder.appending(path: "\(UUID().uuidString) \(item.lastPathComponent)")
    }
    try FileManager.default.moveItem(at: item, to: destination)

    return destination
}

let noPermission = CocoaError(.fileWriteNoPermission)

extension MovedItem {
    var place: URL { trashed ?? URL(filePath: "/nowhere") }
}
