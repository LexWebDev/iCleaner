import Foundation

struct JournalRecord: Codable, Sendable {
    struct Item: Codable, Sendable {
        let from: String
        let to: String?
        var mark: FileMark?
        var category: FileCategory?
        var returned: Bool?
    }

    let app: String
    let bundleIdentifier: String
    var bundlePath: String?
    var cleaning: Bool?
    var finished: Bool?
    let date: Date
    let planned: [String]
    var moved: [Item]
}

extension JournalRecord {
    init(contentsOf file: URL) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        self = try decoder.decode(Self.self, from: Data(contentsOf: file))
    }

    func write(to file: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601

        try encoder.encode(self).write(to: file, options: .atomic)
    }
}
