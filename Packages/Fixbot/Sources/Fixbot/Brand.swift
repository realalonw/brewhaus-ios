#if canImport(UIKit)
import SwiftUI
import UIKit

/// fixbot's look, the same as the web app's: one signature orange, and the orange square with a check.
enum Brand {
    /// `--brand` (light #ff5a1f, dark #ff7a3d).
    static let ui = UIColor { $0.userInterfaceStyle == .dark ? rgb(0xFF7A3D) : rgb(0xFF5A1F) }
    /// `--brand-2`, the light end of the gradient (#ff8a3d, dark #ffa060).
    static let ui2 = UIColor { $0.userInterfaceStyle == .dark ? rgb(0xFFA060) : rgb(0xFF8A3D) }
    /// `--brand-text`: orange that reads as text on a light background (#d9430b, dark #ff9a66).
    static let uiText = UIColor { $0.userInterfaceStyle == .dark ? rgb(0xFF9A66) : rgb(0xD9430B) }

    static let orange = Color(ui)
    static let text = Color(uiText)
    /// `--brand-soft`: behind chips that are on.
    static let soft = Color(UIColor { $0.userInterfaceStyle == .dark ? rgb(0xFF7A3D, 0.14) : rgb(0xFF5A1F, 0.1) })
    /// `--ring`: the glow around a focused text box.
    static let ring = Color(UIColor { $0.userInterfaceStyle == .dark ? rgb(0xFF7A3D, 0.25) : rgb(0xFF5A1F, 0.18) })
    /// The logo and primary buttons: light orange at the top left to the full orange at the bottom right.
    static let gradient = LinearGradient(colors: [Color(ui2), Color(ui)], startPoint: .topLeading, endPoint: .bottomTrailing)

    private static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

/// The fixbot logo: a white check on the orange square.
struct FixbotMark: View {
    var size: CGFloat = 26

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.31, style: .continuous)
            .fill(Brand.gradient)
            .overlay(Check().stroke(Color.white, style: StrokeStyle(lineWidth: size * 0.06, lineCap: .round, lineJoin: .round)).padding(size * 0.23))
            .overlay(RoundedRectangle(cornerRadius: size * 0.31, style: .continuous).stroke(Color.white.opacity(0.25), lineWidth: 0.5))
            .frame(width: size, height: size)
            .shadow(color: Brand.orange.opacity(0.35), radius: size * 0.08, y: size * 0.04)
            .accessibilityHidden(true)
    }

    /// The web logo's icon (`m5 12.5 4.5 4.5L19 7.5` in a 24-point box), which takes 14 of the logo's 26 points.
    private struct Check: Shape {
        func path(in rect: CGRect) -> Path {
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: rect.minX + x / 24 * rect.width, y: rect.minY + y / 24 * rect.height)
            }
            var path = Path()
            path.move(to: point(5, 12.5))
            path.addLine(to: point(9.5, 17))
            path.addLine(to: point(19, 7.5))
            return path
        }
    }
}
#endif
