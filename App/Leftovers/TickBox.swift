import SwiftUI

struct TickBox: View {
    let state: TickState
    let theme: Theme

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(state == .off ? .clear : theme.highlight)
            .strokeBorder(.white.opacity(state == .off ? 0.45 : 0), lineWidth: 1.5)
            .frame(width: 18, height: 18)
            .overlay {
                if state != .off {
                    Image(systemName: state == .on ? "checkmark" : "minus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(theme.actionText)
                }
            }
    }
}

struct PlainRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}
