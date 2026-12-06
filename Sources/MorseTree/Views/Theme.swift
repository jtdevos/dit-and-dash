import SwiftUI

/// Clean printmaker palette: Terracotta Coral (Dit) & Botanical Mint/Jade (Dah)
/// on flat warm slate (Dark) or warm alabaster (Light) — no gradients.
enum MorseTheme {
    static let ditColor = Color(red: 0.85, green: 0.33, blue: 0.30)
    static let dahColor = Color(red: 0.16, green: 0.56, blue: 0.45)
    static let brassColor = Color(red: 0.72, green: 0.56, blue: 0.24)
    static let dangerColor = Color(red: 0.86, green: 0.30, blue: 0.30)
    static let successColor = Color(red: 0.32, green: 0.76, blue: 0.56)

    /// Adaptive Dit color: coral-vermilion in Dark, terracotta coral in Light.
    static func dit(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.96, green: 0.46, blue: 0.42)
            : ditColor
    }

    /// Adaptive Dah color: soft botanical mint in Dark, deep jade in Light.
    static func dah(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.36, green: 0.80, blue: 0.64)
            : dahColor
    }

    /// Adaptive warm sand/ochre accent.
    static func brass(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.88, green: 0.77, blue: 0.50)
            : brassColor
    }

    static func symbolColor(_ symbol: MorseSymbol, _ scheme: ColorScheme = .light) -> Color {
        symbol == .dit ? dit(scheme) : dah(scheme)
    }

    static func paperBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.085, green: 0.09, blue: 0.105)
            : Color(red: 0.965, green: 0.958, blue: 0.945)
    }

    static func surfaceBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.12, green: 0.128, blue: 0.148)
            : Color(red: 0.996, green: 0.994, blue: 0.99)
    }

    static func recessedBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.068, green: 0.072, blue: 0.086)
            : Color(red: 0.925, green: 0.916, blue: 0.90)
    }

    static func inkPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.93, green: 0.93, blue: 0.91)
            : Color(red: 0.15, green: 0.15, blue: 0.16)
    }

    static func inkSecondary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.60, green: 0.62, blue: 0.67)
            : Color(red: 0.44, green: 0.43, blue: 0.42)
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
