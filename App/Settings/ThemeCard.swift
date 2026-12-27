import SwiftUI

struct ThemeCard: View {
    let theme: Theme
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 10) {
                picture
                    .frame(height: 118)
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(
                                isSelected ? theme.action : .white.opacity(0.12), lineWidth: isSelected ? 2 : 1)
                    }

                HStack(spacing: 7) {
                    Text(name).fontWeight(isSelected ? .medium : .regular)

                    if isSelected {
                        Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(theme.highlight)
                    }
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var name: LocalizedStringKey {
        switch theme.id {
        case .deepWater: "Глубокая вода"
        case .graphite: "Графит и медь"
        }
    }

    private var picture: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                ForEach([34, 44, 28, 40], id: \.self) { width in
                    Capsule().fill(.white.opacity(0.18)).frame(width: width, height: 5)
                }
            }
            .frame(width: 72)
            .frame(maxHeight: .infinity)
            .background(theme.sidebar)

            VStack(alignment: .leading, spacing: 9) {
                Capsule().fill(theme.highlight).frame(width: 58, height: 9)
                Capsule().fill(.white.opacity(0.25)).frame(width: 96, height: 5)
                Capsule().fill(.white.opacity(0.16)).frame(width: 74, height: 5)

                Spacer(minLength: 0)

                Capsule().fill(theme.action).frame(width: 46, height: 15).frame(
                    maxWidth: .infinity, alignment: .trailing)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background { LivingBackground(theme: theme, isMoving: false) }
        }
        .accessibilityHidden(true)
    }
}
