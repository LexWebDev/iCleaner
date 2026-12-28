import Foundation
import iCleanerCore

enum OrphanText {
    static func reason(_ file: Leftover) -> String {
        let reason: LocalizedStringResource =
            switch file.reason {
            case .bundleIdentifier where file.certainty == .possible: "Стоит другое приложение этой компании"
            case .bundleIdentifier: "Приложения с таким идентификатором нет"
            default: LeftoverText.reason(file.reason)
            }
        let text = String(localized: reason)

        return file.mayContainDocuments
            ? "\(text). \(String(localized: "Может содержать твои документы"))" : text
    }

    static func summary(of group: OrphanGroup) -> String {
        let date = group.modified?.formatted(date: .abbreviated, time: .omitted)
        let changed = date.map { String(localized: "Изменено: \($0)") }
        let doubt = group.certainty == .certain ? nil : String(localized: "Возможно")

        return [doubt, changed].compactMap(\.self).joined(separator: " · ")
    }
}
