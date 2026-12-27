import Foundation

public struct ItemKey: Sendable {
    private static let serviceExtensions = [".plist", ".savedstate", ".binarycookies"]
    private static let groupPrefix = "group."
    private static let teamLength = 10
    private static let uuidLength = 36

    public let name: String
    public let identifier: String

    public init(fileName: String) {
        name = Self.normalize(fileName)

        let withoutTeam = Self.startsWithTeam(fileName) ? String(name.dropFirst(Self.teamLength + 1)) : name
        identifier =
            withoutTeam.hasPrefix(Self.groupPrefix)
            ? String(withoutTeam.dropFirst(Self.groupPrefix.count))
            : withoutTeam
    }

    static func normalize(_ text: String) -> String {
        var result = text.precomposedStringWithCanonicalMapping.lowercased()

        if result.hasPrefix(".") {
            result.removeFirst()
        }

        for serviceExtension in serviceExtensions where result.hasSuffix(serviceExtension) {
            result.removeLast(serviceExtension.count)
        }

        return withoutMachineIdentifier(result)
    }

    private static func startsWithTeam(_ fileName: String) -> Bool {
        let start = Array(fileName.utf8.prefix(teamLength + 1))
        guard start.count == teamLength + 1, start.last == UInt8(ascii: ".") else { return false }

        return start.dropLast().allSatisfy { character in
            (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(character)
                || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(character)
        }
    }

    private static func withoutMachineIdentifier(_ text: String) -> String {
        guard let separator = text.lastIndex(of: "_") else { return text }

        let suffix = text[text.index(after: separator)...]
        guard suffix.utf8.count == uuidLength, UUID(uuidString: String(suffix)) != nil else { return text }

        return String(text[..<separator])
    }
}
