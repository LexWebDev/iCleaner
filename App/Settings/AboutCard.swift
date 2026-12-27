import SwiftUI

struct AboutCard: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }

    var body: some View {
        HStack(spacing: 16) {
            AppIcon(bundleURL: Bundle.main.bundleURL, side: 64)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "iCleaner").font(.title3.weight(.semibold))
                Text("Версия \(version)").foregroundStyle(.secondary)

                Text("Убирает приложения вместе с хвостами. Всё уходит в корзину.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
        }
        .settingsCard()
        .accessibilityElement(children: .combine)
    }
}
