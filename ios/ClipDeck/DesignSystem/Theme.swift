import SwiftUI

/// Design tokens. See docs/DESIGN.md for the reasoning.
enum Theme {
    /// Console-grey background of every screen (the "shell").
    static let shell = Color("Shell")
    /// Raised surfaces: the player's bottom screen, sheets, rows.
    static let panel = Color("Panel")
    static let ink = Color("Ink")
    static let inkSoft = Color("InkSoft")
    /// Aqua: current subtitle, selection, primary actions.
    static let accent = Color.accentColor
    /// Sunflower: reserved for "waiting to sync".
    static let pending = Color("Pending")
    static let danger = Color("Danger")
    /// Idle control fill: Shell-like on a light panel, a lighter layer on a dark one (depth in dark mode).
    static let controlFill = ink.opacity(0.07)
    /// Translucent border that blends into whatever is behind it.
    static let hairline = ink.opacity(0.10)

    /// One bright hue per show tile, like the colourful icons on a 3DS home menu. Chosen in oklch so they read as
    /// equally light.
    static let tileHues: [Color] = [
        Color(oklch: 0.68, 0.16, 25), // coral
        Color(oklch: 0.72, 0.15, 58), // tangerine
        Color(oklch: 0.68, 0.15, 145), // leaf
        Color(oklch: 0.68, 0.12, 232), // aqua
        Color(oklch: 0.64, 0.15, 295), // grape
        Color(oklch: 0.66, 0.17, 355), // rose
    ]

    static func hue(_ index: Int) -> Color {
        let count = tileHues.count
        return tileHues[((index % count) + count) % count]
    }
}

extension Color {
    /// An oklch colour (lightness 0...1, chroma, hue in degrees), clamped to sRGB.
    init(oklch lightness: Double, _ chroma: Double, _ hue: Double, opacity: Double = 1) {
        let rgb = Self.linearSRGB(oklch: lightness, chroma, hue).map { min(max($0, 0), 1) }
        self.init(.sRGBLinear, red: rgb[0], green: rgb[1], blue: rgb[2], opacity: opacity)
    }

    /// Björn Ottosson's OKLab to linear sRGB, unclamped.
    nonisolated static func linearSRGB(oklch lightness: Double, _ chroma: Double, _ hue: Double) -> [Double] {
        let a = chroma * cos(hue * .pi / 180), b = chroma * sin(hue * .pi / 180)
        let l = pow(lightness + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m = pow(lightness - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s = pow(lightness - 0.0894841775 * a - 1.2914855480 * b, 3)
        return [
            4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
        ]
    }
}

extension View {
    /// Three faint shadows instead of one big one.
    func layeredShadow(_ color: Color = .black, strength: Double = 1) -> some View {
        shadow(color: color.opacity(0.10 * strength), radius: 1, y: 1)
            .shadow(color: color.opacity(0.08 * strength), radius: 4, y: 3)
            .shadow(color: color.opacity(0.06 * strength), radius: 12, y: 8)
    }
}

extension Font {
    static let deckLargeTitle = Font.system(.largeTitle, design: .rounded, weight: .heavy)
    static let deckTitle = Font.system(.title2, design: .rounded, weight: .bold)
    static let deckHeadline = Font.system(.headline, design: .rounded, weight: .bold)
    static let deckBody = Font.system(.body, design: .rounded)
    static let deckCallout = Font.system(.callout, design: .rounded, weight: .medium)
    static let deckCaption = Font.system(.caption, design: .rounded, weight: .semibold)
    static let deckTime = Font.system(.caption, design: .rounded, weight: .semibold).monospacedDigit()
}

enum Spacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
}

/// Corner radii by hierarchy: big tiles are the roundest, small controls the least.
enum Radius {
    static let tile: CGFloat = 26
    static let panel: CGFloat = 22
    static let control: CGFloat = 14
    static let chip: CGFloat = 10
}
