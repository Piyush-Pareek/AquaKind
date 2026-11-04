import SwiftUI

/// Colours, fonts and sizes copied from the AquaKind HTML/Figma screens,
/// so every SwiftUI screen matches the prototype.
enum Theme {
    // MARK: Colours

    /// Navy "ink": every outline and almost all text.
    static let ink = Color(hex: 0x0B3954)
    static let cream = Color(hex: 0xFFFDF8)
    /// Yellow of the main buttons.
    static let sunshine = Color(hex: 0xFFC93C)
    static let amber = Color(hex: 0xE0A800)
    static let alertRed = Color(hex: 0xC9372C)

    static let leaf = Color(hex: 0x5CC46B)
    static let leafDark = Color(hex: 0x2E7D4A)
    static let mint = Color(hex: 0x7FE0C4)

    static let coral = Color(hex: 0xFF8A4C)
    static let tangerine = Color(hex: 0xFFB347)
    static let violet = Color(hex: 0x8E7CF0)
    static let lemon = Color(hex: 0xFFE27A)
    static let pink = Color(hex: 0xFF8FB8)
    static let hotPink = Color(hex: 0xF56FA1)
    static let blush = Color(hex: 0xFF5C8A)
    static let sky = Color(hex: 0x5B8DEF)
    static let skyDark = Color(hex: 0x3D6FD8)

    static let waterTop = Color(hex: 0x8EDBEA)
    static let waterMid = Color(hex: 0x62CCE1)
    static let waterDeep = Color(hex: 0x43B7D4)
    static let paleWater = Color(hex: 0xBFEFFF)
    static let sand = Color(hex: 0xF3D98B)
    static let rock = Color(hex: 0xA9B4C2)
    static let rockLight = Color(hex: 0xC3CCD6)
    static let coralPlant = Color(hex: 0xFF7A8A)
    static let shell = Color(hex: 0xFFB5A7)
    static let starfish = Color(hex: 0xFF7A59)

    // MARK: Sizes

    /// Every outline in the prototype is 4 pt.
    static let outline: CGFloat = 4
    /// Apple's recommended minimum tap target. Kids get bigger ones everywhere.
    static let minTap: CGFloat = 44
    /// The prototype was drawn on an 11-inch iPad in landscape.
    static let designSize = CGSize(width: 1194, height: 834)

    // MARK: Fonts

    /// Rounded system font standing in for Baloo 2 until we bundle it.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension Color {
    /// `Color(hex: 0x0B3954)`, same numbers as the CSS.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
