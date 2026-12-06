import SwiftUI

/// Transit / bus-route map palette: Pastel Red (Dit) & Pastel Blue (Dah)
/// on crisp flat dark slate (Dark) or warm paper (Light) — no gradients.
enum MorseTheme {
    static let ditColor = Color(red: 0.88, green: 0.43, blue: 0.46)
    static let dahColor = Color(red: 0.35, green: 0.61, blue: 0.87)
    static let brassColor = Color(red: 0.76, green: 0.62, blue: 0.30)
    static let dangerColor = Color(red: 0.88, green: 0.34, blue: 0.36)
    static let successColor = Color(red: 0.42, green: 0.78, blue: 0.58)

    /// Adaptive Dit color: pastel red / rose.
    static func dit(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.96, green: 0.56, blue: 0.59)
            : ditColor
    }

    /// Adaptive Dah color: pastel sky / periwinkle blue.
    static func dah(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.54, green: 0.77, blue: 0.96)
            : dahColor
    }

    /// Adaptive warm cream-gold station hub accent.
    static func brass(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.93, green: 0.83, blue: 0.56)
            : brassColor
    }

    static func symbolColor(_ symbol: MorseSymbol, _ scheme: ColorScheme = .light) -> Color {
        symbol == .dit ? dit(scheme) : dah(scheme)
    }

    static func paperBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.085, green: 0.092, blue: 0.112)
            : Color(red: 0.962, green: 0.958, blue: 0.946)
    }

    static func surfaceBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.118, green: 0.128, blue: 0.154)
            : Color(red: 0.996, green: 0.994, blue: 0.99)
    }

    static func recessedBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.068, green: 0.074, blue: 0.092)
            : Color(red: 0.922, green: 0.916, blue: 0.902)
    }

    static func inkPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.94, green: 0.94, blue: 0.93)
            : Color(red: 0.15, green: 0.15, blue: 0.17)
    }

    static func inkSecondary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.62, green: 0.65, blue: 0.71)
            : Color(red: 0.44, green: 0.44, blue: 0.45)
    }

    static func subtleBorder(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.08)
    }
}

/// Crisp flat dot-grid background (no gradients).
struct DotGridBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 24
            let dotColor = colorScheme == .dark
                ? Color.white.opacity(0.055)
                : Color.black.opacity(0.055)

            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    let rect = CGRect(x: x - 0.85, y: y - 0.85, width: 1.7, height: 1.7)
                    context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                    x += spacing
                }
                y += spacing
            }
        }
        .allowsHitTesting(false)
    }
}
