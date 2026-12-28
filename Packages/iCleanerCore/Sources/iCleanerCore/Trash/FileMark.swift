import Foundation

/// Tells a file apart after a restart. A device number may change then, so the volume is remembered instead.
public struct FileMark: Codable, Sendable, Equatable {
    let volume: String
    let fileNumber: UInt64
    let owner: UInt32
    let folder: String

    static func volume(at folder: String) -> String? {
        let values = try? URL(filePath: folder).resourceValues(forKeys: [.volumeUUIDStringKey])

        return values?.volumeUUIDString
    }
}

extension MovedItem {
    var mark: FileMark? {
        guard let origin, let volume = origin.volume else { return nil }

        return FileMark(
            volume: volume, fileNumber: origin.identity.fileNumber, owner: origin.identity.owner, folder: origin.folder)
    }
}
