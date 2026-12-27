import Foundation
import iCleanerCore

enum RemovalText {
    static func reason(_ error: TrashError) -> LocalizedStringResource {
        switch error {
        case .cancelled: "Пароль не введён или Finder отказал"
        case .permissionDenied: "Не хватает прав"
        case .automationDenied: "Нет разрешения управлять Finder"
        case .destinationExists: "На старом месте уже есть файл с таким именем"
        case .notInTrash: "Файла больше нет в корзине"
        case .changedSinceRemoval: "Файл или его папку успели заменить"
        case .outsideAllowedFolders: "iCleaner не трогает файлы в этом месте"
        case .applicationMissing: "Приложения нет на прежнем месте. Обнови список: ⌘R"
        case .sharedNotConfirmed: "Общий файл, удаление не подтверждено"
        case .failed(let text): "macOS ответила: \(text)"
        }
    }
}
