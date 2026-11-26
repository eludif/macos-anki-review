import AppKit
import SwiftUI

/// Palette taken from a ruled index card and from Anki's own colour meanings.
enum Theme {
    /// Text and the primary action: fountain-pen ink.
    static let ink = dynamic(light: 0x1F2A5A, dark: 0xDCE3F5)
    static let inkOnFill = dynamic(light: 0xFFFFFF, dark: 0x111735)
    static let graphite = dynamic(light: 0x5A5F70, dark: 0x9AA3BC)

    /// Card stock and the desk it sits on.
    static let card = dynamic(light: 0xFFFFFF, dark: 0x1B2240)
    static let desk = dynamic(light: 0xE9EDF3, dark: 0x111632)
    static let ruleBlue = dynamic(light: 0xBFD0EA, dark: 0x34406A)
    static let edge = dynamic(light: 0x1F2A5A, dark: 0xFFFFFF, alpha: 0.12)

    /// Anki: new is blue, learning and Again are red, due and Good are green.
    static let new = dynamic(light: 0x2F6FDB, dark: 0x79A8F7)
    static let marginRed = dynamic(light: 0xD8453B, dark: 0xF07A70)
    static let recallGreen = dynamic(light: 0x2A9461, dark: 0x62CB93)

    static func cardFont(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "Charter-Bold" : "Charter-Roman", size: size)
    }

    static func dynamic(light: UInt32, dark: UInt32, alpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light, alpha: alpha)
        })
    }

    /// Menu bar glyph: an index card with its header rule. Template, so macOS tints it.
    static let menuBarIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 14), flipped: true) { _ in
            let card = NSBezierPath(roundedRect: NSRect(x: 1, y: 1.5, width: 16, height: 11), xRadius: 2, yRadius: 2)
            card.lineWidth = 1.5
            NSColor.black.setStroke()
            card.stroke()
            NSColor.black.setFill()
            NSBezierPath(rect: NSRect(x: 1.75, y: 4.2, width: 14.5, height: 1.5)).fill()
            NSBezierPath(roundedRect: NSRect(x: 4, y: 8, width: 7, height: 1.3), xRadius: 0.65, yRadius: 0.65).fill()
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

/// Faint ruled lines and a red header rule, as on a 3×5 index card.
struct IndexCardBackground: View {
    var headerInset: CGFloat = 30
    var lineSpacing: CGFloat = 24
    var cornerRadius: CGFloat = 10
    var ruled = true

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(Theme.card)
            Canvas { context, size in
                var y = headerInset + lineSpacing
                while ruled, y < size.height - 8 {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                                 with: .color(Theme.ruleBlue.opacity(0.55)))
                    y += lineSpacing
                }
                context.fill(Path(CGRect(x: 0, y: headerInset, width: size.width, height: 1.5)),
                             with: .color(Theme.marginRed.opacity(0.85)))
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(Theme.edge))
        .shadow(color: Color(hex: 0x1F2A5A).opacity(0.10), radius: 0.5, y: 1)
        .shadow(color: Color(hex: 0x1F2A5A).opacity(0.10), radius: 10, y: 6)
    }
}

/// Brand mark: two index cards, the front one ruled.
struct BrandMark: View {
    var size: CGFloat = 20

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
                .fill(Theme.ruleBlue)
                .frame(width: size * 0.86, height: size * 0.6)
                .rotationEffect(.degrees(-8))
                .offset(x: size * 0.04, y: -size * 0.1)
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: size * 0.12, style: .continuous).fill(.white)
                Rectangle().fill(Color(hex: 0xD8453B))
                    .frame(height: max(1, size * 0.06))
                    .padding(.top, size * 0.16)
                Rectangle().fill(Color(hex: 0xBFD0EA))
                    .frame(height: max(1, size * 0.05))
                    .padding(.top, size * 0.33)
                    .padding(.horizontal, size * 0.1)
            }
            .frame(width: size * 0.86, height: size * 0.6)
            .overlay(RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
                .strokeBorder(Color(hex: 0x1F2A5A).opacity(0.25), lineWidth: 0.75))
            .offset(y: size * 0.1)
        }
        .frame(width: size, height: size)
    }
}
