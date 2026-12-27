import SwiftUI

struct LivingBackground: View {
    private static let swapDuration = 7.0

    let theme: Theme
    let isMoving: Bool

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var angle = Angle.zero
    @State private var brightness = 1.0

    var body: some View {
        GeometryReader { geometry in
            let side = hypot(geometry.size.width, geometry.size.height)

            ZStack {
                light(theme.glow, diameter: side * 1.15)
                    .position(corner(.topLeading, in: geometry.size, side: side))

                light(theme.secondGlow, diameter: side)
                    .position(corner(.bottomTrailing, in: geometry.size, side: side))
            }
            .frame(width: side, height: side)
            .rotationEffect(angle)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
            .opacity(brightness)
        }
        .background(theme.detail)
        .clipped()
        // The lights are larger than the page. Clipping hides the rest, but it would still catch clicks on the list.
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: isMoving, initial: true) { isMoving ? start() : settle() }
    }

    private func light(_ color: Color, diameter: CGFloat) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    stops: [
                        .init(color: color, location: 0),
                        .init(color: color.opacity(0.55), location: 0.35),
                        .init(color: color.opacity(0), location: 1),
                    ],
                    center: .center, startRadius: 0, endRadius: diameter / 2)
            )
            .frame(width: diameter, height: diameter)
    }

    private func corner(_ alignment: Alignment, in size: CGSize, side: CGFloat) -> CGPoint {
        let direction: CGFloat = alignment == .topLeading ? -1 : 1

        return CGPoint(x: side / 2 + direction * size.width * 0.38, y: side / 2 + direction * size.height * 0.5)
    }

    private func start() {
        withAnimation(.easeInOut(duration: Self.swapDuration).repeatForever(autoreverses: true)) {
            if reducesMotion {
                brightness = 0.6
            } else {
                angle = .degrees(180)
            }
        }
    }

    private func settle() {
        withAnimation(.easeOut(duration: 2)) {
            angle = .zero
            brightness = 1
        }
    }
}
