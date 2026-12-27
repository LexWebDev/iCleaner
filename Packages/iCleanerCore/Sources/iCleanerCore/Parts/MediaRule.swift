import Foundation

public struct MediaRule: Sendable {
    /// Rules checked on a real Mac. Nothing goes here from memory.
    public static let verified: [MediaRule] = telegram

    private static let telegram = ["", "stable/", "appstore/"].map { place in
        MediaRule(folderName: "6N38VWS5BX.ru.keepcoder.Telegram", path: "\(place)account-*/postbox/media")
    }

    private let folderName: String
    private let pattern: [String]

    public init(folderName: String, path: String) {
        self.folderName = folderName
        pattern = path.split(separator: "/").map(String.init)
    }

    func matches(_ path: [String], in leftover: Leftover) -> Bool {
        leftover.url.lastPathComponent == folderName
            && path.count == pattern.count
            && zip(path, pattern).allSatisfy(Self.matches)
    }

    private static func matches(name: String, pattern: String) -> Bool {
        pattern.hasSuffix("*") ? name.hasPrefix(pattern.dropLast()) : name == pattern
    }
}
