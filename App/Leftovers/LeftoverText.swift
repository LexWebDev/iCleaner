import Foundation
import SwiftUI
import iCleanerCore

enum LeftoverText {
    static func title(of kind: FileGroup.Kind, appName: String) -> Text {
        switch kind {
        case .category(.application): Text("Приложение")
        case .category(.cache): Text("Кэш")
        case .category(.media): Text("Медиа")
        case .category(.data): Text("Данные и настройки")
        case .category(.logs): Text("Журналы")
        case .possible: Text("Возможно, от \(appName)")
        case .shared: Text("Общие с другими приложениями")
        }
    }

    static func explanation(of group: FileGroup) -> Text {
        switch group.kind {
        case .category(.application): Text(verbatim: group.parts.first?.url.lastPathComponent ?? "")
        case .category(.cache): Text("Приложение создаст его заново")
        case .category(.media): Text("Скачанные фото, видео и файлы. Из секретных чатов могут не вернуться")
        case .category(.data) where group.parts.contains { $0.leftover.mayContainDocuments }:
            Text("Внутри могут быть твои документы, они не отмечены")
        case .category(.data): Text("Вход в аккаунт, настройки, рабочие файлы")
        case .category(.logs): Text("Записи о работе и сбоях")
        case .possible: Text("Проверь сам, поэтому не отмечено")
        case .shared: Text("Нужны не только этому приложению")
        }
    }

    static func reason(_ reason: MatchReason) -> LocalizedStringResource {
        switch reason {
        case .application: "Само приложение"
        case .bundleIdentifier: "Совпал идентификатор"
        case .nestedIdentifier: "Компонент приложения"
        case .applicationGroup: "Общая группа приложения"
        case .dataFolder, .vendorFolder: "Папка данных приложения"
        case .nameOnly: "Совпало только имя"
        case .sameVendor: "Тот же разработчик, другой продукт"
        case .chromeWebApp: "Веб-приложение Chrome"
        case .updaterFolder: "Скачанные обновления приложения"
        case .engineFolder: "Похоже на папку данных приложения"
        }
    }

    static func details(of part: AppPart, mode: PageMode) -> String {
        guard part.isNested else { return details(of: part.leftover) }
        let owner = path(of: part.leftover.url)

        return mode == .remove
            ? String(localized: "Удалится вместе с \(owner)")
            : String(localized: "Внутри \(owner)")
    }

    static func details(of leftover: Leftover) -> String {
        var parts = [String(localized: reason(leftover.reason))]

        if !leftover.sharedWith.isEmpty {
            parts.append(String(localized: "Используют также: \(leftover.sharedWith.formatted(.list(type: .and)))"))
        }

        if leftover.mayContainDocuments {
            parts.append(String(localized: "Может содержать твои документы"))
        }

        return parts.joined(separator: ". ")
    }

    static func unreadable(_ folders: [URL]) -> String? {
        guard !folders.isEmpty else { return nil }
        let paths = folders.map { path(of: $0) }.formatted(.list(type: .and))

        return String(localized: "Не удалось прочитать, поэтому список может быть неполным: \(paths)")
    }

    static func path(of part: AppPart) -> String {
        path(of: part.url)
    }

    static func path(of url: URL, home: URL = .homeDirectory) -> String {
        let path = url.path(percentEncoded: false).trimmingSuffix("/")
        let homePath = home.path(percentEncoded: false).trimmingSuffix("/")
        let libraryPrefix = homePath + "/Library/"

        if path.hasPrefix(libraryPrefix) {
            return String(path.dropFirst(libraryPrefix.count))
        }

        return path.hasPrefix(homePath + "/") ? "~" + path.dropFirst(homePath.count) : path
    }
}

extension String {
    fileprivate func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}
