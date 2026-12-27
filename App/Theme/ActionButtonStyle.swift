import SwiftUI

struct ActionButtonStyle: ButtonStyle {
    let theme: Theme
    var isCompact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, isCompact ? 14 : 24)
            .padding(.vertical, isCompact ? 6 : 11)
            .foregroundStyle(theme.actionText)
            .background(theme.action, in: .rect(cornerRadius: isCompact ? 8 : 11))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
