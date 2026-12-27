import SwiftUI

enum ThemeID: String, CaseIterable {
    case deepWater
    case graphite
}

struct Theme: Identifiable, Sendable {
    let id: ThemeID
    let sidebar: Color
    let detail: Color
    let glow: Color
    let secondGlow: Color
    let action: Color
    let actionText: Color
    let highlight: Color
}

extension Theme {
    static let deepWater = Theme(
        id: .deepWater,
        sidebar: Color(hex: 0x06202E),
        detail: Color(hex: 0x0A2C3B),
        glow: Color(hex: 0x12594F),
        secondGlow: Color(hex: 0x14496B),
        action: Color(hex: 0x4FD8B4),
        actionText: Color(hex: 0x03251F),
        highlight: Color(hex: 0xB4F5E2)
    )

    static let graphite = Theme(
        id: .graphite,
        sidebar: Color(hex: 0x1B1A1D),
        detail: Color(hex: 0x232126),
        glow: Color(hex: 0x4A332C),
        secondGlow: Color(hex: 0x3A3347),
        action: Color(hex: 0xF08A55),
        actionText: Color(hex: 0x2A1208),
        highlight: Color(hex: 0xFFC9A8)
    )

    static func theme(for id: ThemeID) -> Theme {
        switch id {
        case .deepWater: .deepWater
        case .graphite: .graphite
        }
    }
}

extension Color {
    fileprivate init(hex: UInt32) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255

        self.init(.sRGB, red: red, green: green, blue: blue)
    }
}
