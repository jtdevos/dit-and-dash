import SwiftUI

/// Warm mid-century field-guide & brass telegraph palette that adapts cleanly to light and dark mode.
enum MorseTheme {
    // Primary branch colors
    static let ditColor = Color(red: 0.90, green: 0.48, blue: 0.16)       // Warm tangerine-amber
    static let dahColor = Color(red: 0.12, green: 0.56, blue: 0.64)       // Deep electric teal
    static let brassColor = Color(red: 0.78, green: 0.60, blue: 0.25)     // Brushed brass
    static let dangerColor = Color(red: 0.82, green: 0.27, blue: 0.24)    // Reset crimson
    static let successColor = Color(red: 0.22, green: 0.65, blue: 0.42)   // Practice match green

    static func paperBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.11, green: 0.12, blue: 0.14)
            : Color(red: 0.975, green: 0.962, blue: 0.935)
    }

    static func surfaceBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.15, green: 0.165, blue: 0.19)
            : Color(red: 0.995, green: 0.99, blue: 0.978)
    }

    static func recessedBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.085, green: 0.095, blue: 0.11)
            : Color(red: 0.935, green: 0.918, blue: 0.882)
    }

    static func inkPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.95, green: 0.93, blue: 0.89)
            : Color(red: 0.16, green: 0.15, blue: 0.14)
    }

    static func inkSecondary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.65, green: 0.64, blue: 0.61)
            : Color(red: 0.44, green: 0.41, blue: 0.37)
    }

    static func subtleBorder(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.09)
    }

    static func symbolColor(_ symbol: MorseSymbol) -> Color {
        symbol == .dit ? ditColor : dahColor
    }
}

/// Subtle drafting-paper dot grid background for the tree canvas.
struct DotGridBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 24
            let dotColor = colorScheme == .dark
                ? Color.white.opacity(0.05)
                : Color.black.opacity(0.06)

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
