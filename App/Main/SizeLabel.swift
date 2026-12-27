import SwiftUI

struct SizeLabel: View {
    let size: ItemSize

    var body: some View {
        switch size {
        case .pending:
            Text(verbatim: "…").accessibilityLabel("Размер считается")
        case .unknown:
            Text(verbatim: "—").help("Размер неизвестен: нет доступа").accessibilityLabel("Размер неизвестен")
        case .known(let bytes):
            Text(bytes, format: .byteCount(style: .file)).monospacedDigit()
        }
    }
}
