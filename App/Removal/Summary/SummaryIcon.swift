import SwiftUI

struct SummaryIcon: View {
    enum Outcome {
        case trashed
        case cleaned
        case returned
        case needsAttention

        fileprivate var symbol: String {
            switch self {
            case .trashed: "trash.fill"
            case .cleaned: "sparkles"
            case .returned: "arrow.uturn.backward"
            case .needsAttention: "exclamationmark"
            }
        }
    }

    let bundleURL: URL
    let outcome: Outcome
    let theme: Theme

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isSettled = false
    @State private var isSignShown = false

    var body: some View {
        AppIcon(bundleURL: bundleURL, side: 76)
            .scaleEffect(isSettled ? 1.25 : 1.05)
            .frame(width: 100, height: 100)
            .overlay(alignment: .bottomTrailing) { sign }
            .background { light }
            .onAppear(perform: appear)
            .accessibilityHidden(true)
    }

    private var sign: some View {
        Image(systemName: outcome.symbol)
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(theme.actionText)
            .frame(width: 32, height: 32)
            .background(theme.action, in: .circle)
            .overlay { Circle().stroke(theme.detail, lineWidth: 3) }
            .scaleEffect(isSignShown ? 1 : 0.2)
            .opacity(isSignShown ? 1 : 0)
            .offset(x: 6, y: 6)
    }

    private var light: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [theme.action.opacity(0.32), theme.action.opacity(0)], center: .center, startRadius: 20,
                    endRadius: 150)
            )
            .frame(width: 300, height: 300)
            .scaleEffect(isSettled ? 1 : 0.6)
            .opacity(isSettled ? 1 : 0)
            .allowsHitTesting(false)
    }

    private func appear() {
        guard !reducesMotion else {
            isSettled = true
            isSignShown = true
            return
        }

        withAnimation(.spring(duration: 0.7, bounce: 0.3)) { isSettled = true }
        withAnimation(.spring(duration: 0.45, bounce: 0.45).delay(0.35)) { isSignShown = true }
    }
}
