import AppKit
import SwiftUI

/// Matches the website: near-black glass in dark mode, clean white in light mode,
/// an indigo brand, and Anki's own colours for counts and answers.
enum Theme {
    static let text = dynamic(light: 0x111318, dark: 0xF4F5F7)
    static let muted = dynamic(light: 0x5F6472, dark: 0xA1A6B3)
    static let faint = dynamic(light: 0x8B90A0, dark: 0x6C7180)

    static let panel = dynamic(light: 0xF6F7F9, dark: 0x1A1C26)
    static let cardTop = dynamic(light: 0xFFFFFF, dark: 0x252937)
    static let cardBottom = dynamic(light: 0xFBFBFD, dark: 0x20232F)
    static let tile = dynamic(light: 0xFFFFFF, dark: 0x1D2029)
    static let line = dynamic(light: 0x000000, dark: 0xFFFFFF, alpha: 0.08)

    /// The one main action: white on dark, near-black on light.
    static let primary = dynamic(light: 0x111318, dark: 0xFFFFFF)
    static let onPrimary = dynamic(light: 0xFFFFFF, dark: 0x0B0C10)

    static let indigo = dynamic(light: 0x4B4FD6, dark: 0x7C80F5)
    static let new = dynamic(light: 0x2F6FDB, dark: 0x6FA3F7)
    static let learning = dynamic(light: 0xD8453B, dark: 0xF2766D)
    static let due = dynamic(light: 0x2A9461, dark: 0x5CC98F)
    static let amber = dynamic(light: 0xB7791F, dark: 0xF5B544)

    static func dynamic(light: UInt32, dark: UInt32, alpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light, alpha: alpha)
        })
    }

    /// Menu bar glyph: a card with a header line. Template, so macOS tints it.
    static let menuBarIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 14), flipped: true) { _ in
            let card = NSBezierPath(roundedRect: NSRect(x: 1, y: 1.5, width: 16, height: 11), xRadius: 2.2, yRadius: 2.2)
            card.lineWidth = 1.5
            NSColor.black.setStroke()
            card.stroke()
            let lines = NSBezierPath()
            lines.lineWidth = 1.5
            lines.lineCapStyle = .round
            lines.move(to: NSPoint(x: 1.8, y: 5))
            lines.line(to: NSPoint(x: 16.2, y: 5))
            lines.move(to: NSPoint(x: 4.5, y: 8.7))
            lines.line(to: NSPoint(x: 11, y: 8.7))
            lines.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Anki Review"
        return image
    }()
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

/// The brand mark: an indigo tile holding a card with a gold arc.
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
    }
}

/// The card surface used for every state: a soft gradient with a hairline edge.
struct CardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(LinearGradient(colors: [Theme.cardTop, Theme.cardBottom], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Theme.line))
    }
}

extension View {
    func cardSurface() -> some View { modifier(CardSurface()) }
}
