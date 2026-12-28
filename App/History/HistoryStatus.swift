import SwiftUI
import iCleanerCore

enum HistoryStatus: Equatable {
    case returnable(Int, of: Int)
    case returned(Int, of: Int)
    case gone
    case unmarked
    case refused
    case folderMissing
    case noAccess
    case interrupted

    init(of entry: HistoryEntry) {
        let states = entry.items.map(\.state)
        let left = entry.returnable.count
        let returned = states.count { $0 == .returned }

        if states.isEmpty {
            self = .interrupted
        } else if left > 0 {
            self = .returnable(left, of: states.count)
        } else if states.contains(.noAccess) {
            self = .noAccess
        } else if states.contains(.refused) {
            self = .refused
        } else if states.contains(.folderMissing) {
            self = .folderMissing
        } else if returned > 0 {
            self = .returned(returned, of: states.count)
        } else {
            self = states.contains(.unmarked) ? .unmarked : .gone
        }
    }

    var text: LocalizedStringResource {
        switch self {
        case .returnable(let left, let total) where left == total: "\(total) файлов"
        case .returnable(let left, let total): "\(left) из \(total) ещё в корзине"
        case .returned(let returned, let total) where returned == total: "Возвращено"
        case .returned(let returned, let total): "Возвращено \(returned) из \(total)"
        case .gone: "В корзине уже нет"
        case .unmarked: "Вернуть можно только вручную"
        case .refused: "Сюда iCleaner файлы не возвращает"
        case .folderMissing: "Папки, где лежал файл, сейчас нет"
        case .noAccess: "Нет доступа к корзине"
        case .interrupted: "Файлы остались на месте"
        }
    }
}

extension HistoryItem.State {
    var text: LocalizedStringResource {
        switch self {
        case .inTrash: "В корзине"
        case .gone: "В корзине уже нет"
        case .returned: "Возвращено"
        case .unmarked: "Вернуть можно только вручную"
        case .refused: "Сюда iCleaner файлы не возвращает"
        case .folderMissing: "Папки, где лежал файл, сейчас нет"
        case .noAccess: "Нет доступа к корзине"
        }
    }
}
