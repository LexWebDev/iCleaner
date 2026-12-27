import SwiftUI

struct ModeSwitch: View {
    @Binding var mode: PageMode

    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 2) {
            option("Удалить приложение", for: .remove)
            option("Только очистить", for: .clean)
        }
        .padding(2)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 8))
        .accessibilityElement(children: .contain)
    }

    private func option(_ title: LocalizedStringKey, for option: PageMode) -> some View {
        let isSelected = mode == option

        return Button {
            withAnimation(.easeOut(duration: 0.18)) { mode = option }
        } label: {
            Text(title)
                .foregroundStyle(isSelected ? .primary : .secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(.white.opacity(0.2))
                            .matchedGeometryEffect(id: "selection", in: highlight)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
