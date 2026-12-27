import Foundation

enum ReleaseNotes {
    static func text(from notes: String?, language: String) -> String {
        guard let notes else { return "" }
        let sections = sections(of: notes)

        return [language, "en"].compactMap { sections[$0] }.first { !$0.isEmpty } ?? trimmed(notes)
    }

    private static func sections(of notes: String) -> [String: String] {
        var sections: [String: String] = [:]
        var current: String?

        for line in notes.components(separatedBy: .newlines) {
            if let heading = line.wholeMatch(of: /## ([a-z]{2})\s*/) {
                current = String(heading.1)
            } else if let current {
                sections[current, default: ""] += line + "\n"
            }
        }

        return sections.mapValues(trimmed)
    }

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
