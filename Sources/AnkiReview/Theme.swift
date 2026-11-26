import AppKit
import SwiftUI

/// Brand palette. Indigo for focus and depth, gold reserved for moments of success,
/// and Anki's own colours wherever Anki users already know what a colour means.
enum Theme {
    // Brand
    static let indigo = dynamic(light: 0x4B4FD6, dark: 0x7C80F5)
    static let indigoDeep = dynamic(light: 0x3438A8, dark: 0x5A5EE0)
    static let gold = dynamic(light: 0xD99A1E, dark: 0xF2B84B)
    static let midnight = Color(hex: 0x0E1330)

    // Anki's meanings: new = blue, learning = red, due = green.
    static let new = dynamic(light: 0x2F6FDB, dark: 0x6FA3F7)
    static let learning = dynamic(light: 0xD8453B, dark: 0xF2766D)
    static let due = dynamic(light: 0x2A9461, dark: 0x5CC98F)

    // Surfaces
    static let card = dynamic(light: 0xFFFFFF, dark: 0x1C1F33)
    static let well = dynamic(light: 0xF1F2F8, dark: 0x24283F)
    static let hairline = dynamic(light: 0x000000, dark: 0xFFFFFF, alpha: 0.08)

    static func dynamic(light: UInt32, dark: UInt32, alpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light, alpha: alpha)
        })
    }
}

extension Color {
    init(hex: UInt32) { self.init(nsColor: NSColor(hex: hex)) }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

/// The brand mark: an indigo tile holding a card with a gold arc, a trace of something remembered.
struct BrandMark: View {
    var size: CGFloat = 22

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x6266F0), Color(hex: 0x3438A8)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                .fill(.white.opacity(0.35))
                .frame(width: size * 0.5, height: size * 0.36)
                .offset(x: size * 0.06, y: -size * 0.12)
            RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                .fill(.white)
                .frame(width: size * 0.52, height: size * 0.38)
                .offset(x: -size * 0.03, y: size * 0.04)
            Circle()
                .trim(from: 0.55, to: 0.95)
                .stroke(Color(hex: 0xF2B84B), style: StrokeStyle(lineWidth: size * 0.07, lineCap: .round))
                .frame(width: size * 0.26, height: size * 0.26)
                .offset(x: -size * 0.03, y: size * 0.09)
        }
        .frame(width: size, height: size)
        .shadow(color: Color(hex: 0x3438A8).opacity(0.35), radius: size * 0.08, y: size * 0.04)
    }
}
