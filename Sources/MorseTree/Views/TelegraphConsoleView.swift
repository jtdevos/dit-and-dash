import SwiftUI

/// Tactile telegraph control console:
/// - Period (.) timed Dit button
/// - Hyphen (-) timed Dah button
/// - Manual Telegraph Key (Spacebar or mouse hold) with live pilot lamp & dit/dah timing gauge
/// - Word Gap (Return) button
/// - Backspace (Delete) button with short-press undo and long-press reset ring
struct TelegraphConsoleView: View {
    let engine: MorseEngine
    @Environment(\.colorScheme) private var colorScheme

    @State private var isPressingManualKey = false
    @State private var isPressingBackspace = false

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                // Timed Dit (.) & Dah (-) keycaps
                HStack(spacing: 8) {
                    TimedSymbolKeycap(
                        symbol: .dit,
                        shortcutLabel: ".",
                        title: "Dit",
                        isActive: engine.activeTimedSymbol == .dit,
                        colorScheme: colorScheme
                    ) {
                        engine.emitTimedSymbol(.dit)
                    }

                    TimedSymbolKeycap(
                        symbol: .dah,
                        shortcutLabel: "-",
                        title: "Dah",
                        isActive: engine.activeTimedSymbol == .dah,
                        colorScheme: colorScheme
                    ) {
                        engine.emitTimedSymbol(.dah)
                    }
                }

                // Centerpiece: Manual Telegraph Key (Spacebar / Mouse Hold)
                manualTelegraphKey
                    .frame(maxWidth: .infinity)

                // Word Gap & Backspace (Hold to Reset)
                HStack(spacing: 8) {
                    wordGapButton
                    backspaceButton
                }
            }

            // Playful status whisper line
            HStack(spacing: 6) {
                if engine.isBackspaceHeld {
                    Text("Keep holding ⌫ to clear the entire phrase...")
                        .foregroundStyle(MorseTheme.dangerColor)
                } else {
                    Text(engine.statusWhisper)
                        .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
                }
            }
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .frame(height: 16)
            .animation(.easeInOut(duration: 0.15), value: engine.statusWhisper)
            .animation(.easeInOut(duration: 0.12), value: engine.isBackspaceHeld)
        }
    }

    // MARK: - Manual Telegraph Key

    private var manualTelegraphKey: some View {
        let isDown = engine.isManualKeyDown
        let lampOn = engine.isSignalActive
        let liveColor = engine.isManualKeyDown
            ? MorseTheme.symbolColor(engine.liveManualSymbol)
            : MorseTheme.brassColor

        return VStack(spacing: 6) {
            HStack(spacing: 10) {
                // Glowing amber telegraph pilot lamp
                ZStack {
                    Circle()
                        .fill(liveColor.opacity(lampOn ? 0.38 : 0.0))
                        .frame(width: 22, height: 22)
                    Circle()
                        .fill(
                            lampOn
                                ? liveColor
                                : MorseTheme.inkSecondary(colorScheme).opacity(0.28)
                        )
                        .frame(width: 10, height: 10)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(lampOn ? 0.65 : 0.15), lineWidth: 1)
                        )
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(isDown ? (engine.liveManualSymbol == .dit ? "DIT (·)" : "DAH (—)") : "TELEGRAPH KEY")
                        .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                        .tracking(0.6)
                        .foregroundStyle(isDown ? liveColor : MorseTheme.inkPrimary(colorScheme))

                    Text("Hold Space or click & hold")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
                }

                Spacer()

                // Keycap badge for SPACE
                Text("SPACE")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(MorseTheme.recessedBackground(colorScheme))
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1)
                    )
            }

            // Live Dit / Dah threshold gauge
            GeometryReader { geo in
                let thresholdX = geo.size.width * (1.0 / 1.5) // ratio 1.0 = dahThreshold, max shown = 1.5
                let fillWidth = geo.size.width * CGFloat(min(1.0, engine.manualHoldRatio / 1.5))

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(MorseTheme.recessedBackground(colorScheme))

                    if isDown {
                        Capsule()
                            .fill(liveColor)
                            .frame(width: max(6, fillWidth))
                    }

                    // Threshold tick between Dit and Dah
                    Rectangle()
                        .fill(MorseTheme.inkSecondary(colorScheme).opacity(0.45))
                        .frame(width: 1.5, height: 10)
                        .offset(x: thresholdX)
                }
            }
            .frame(height: 6)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(
                    isDown
                        ? liveColor.opacity(colorScheme == .dark ? 0.20 : 0.12)
                        : MorseTheme.surfaceBackground(colorScheme)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    isDown ? liveColor : MorseTheme.brassColor.opacity(0.55),
                    lineWidth: isDown ? 2.2 : 1.4
                )
        )
        .shadow(
            color: Color.black.opacity(isDown ? 0.02 : (colorScheme == .dark ? 0.25 : 0.08)),
            radius: isDown ? 1 : 5,
            y: isDown ? 0 : 3
        )
        .offset(y: isDown ? 1.5 : 0)
        .animation(.easeOut(duration: 0.08), value: isDown)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressingManualKey {
                        isPressingManualKey = true
                        engine.beginManualKey()
                    }
                }
                .onEnded { _ in
                    if isPressingManualKey {
                        isPressingManualKey = false
                        engine.endManualKey()
                    }
                }
        )
    }

    // MARK: - Word Gap Button

    private var wordGapButton: some View {
        Button {
            engine.insertWordSpace()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: "space")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(MorseTheme.inkPrimary(colorScheme))

                HStack(spacing: 3) {
                    Text("Gap")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    Text("↵")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
                }
                .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
            }
            .frame(width: 62, height: 60)
            .background(MorseTheme.surfaceBackground(colorScheme))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1.2)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.2 : 0.05), radius: 3, y: 2)
        }
        .buttonStyle(.plain)
        .help("Commit letter or insert word space (Return)")
    }

    // MARK: - Backspace Button (Short = Undo, Hold = Clear Phrase)

    private var backspaceButton: some View {
        let holding = engine.isBackspaceHeld
        let progress = engine.backspaceHoldProgress

        return ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    holding
                        ? MorseTheme.dangerColor.opacity(colorScheme == .dark ? 0.22 : 0.12)
                        : MorseTheme.surfaceBackground(colorScheme)
                )

            // Hold-to-reset progress fill from bottom
            GeometryReader { geo in
                VStack {
                    Spacer()
                    Rectangle()
                        .fill(MorseTheme.dangerColor.opacity(0.28))
                        .frame(height: geo.size.height * CGFloat(progress))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(spacing: 3) {
                ZStack {
                    if holding && progress > 0.02 {
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(MorseTheme.dangerColor, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 26, height: 26)
                    }
                    Image(systemName: "delete.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(holding ? MorseTheme.dangerColor : MorseTheme.inkPrimary(colorScheme))
                }
                .frame(height: 24)

                Text(holding ? "Clear..." : "Undo")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(holding ? MorseTheme.dangerColor : MorseTheme.inkSecondary(colorScheme))
            }
        }
        .frame(width: 72, height: 60)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    holding ? MorseTheme.dangerColor : MorseTheme.subtleBorder(colorScheme),
                    lineWidth: holding ? 1.8 : 1.2
                )
        )
        .shadow(color: Color.black.opacity(holding ? 0.02 : (colorScheme == .dark ? 0.2 : 0.05)), radius: 3, y: holding ? 0 : 2)
        .offset(y: holding ? 1.5 : 0)
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressingBackspace {
                        isPressingBackspace = true
                        engine.beginBackspace()
                    }
                }
                .onEnded { _ in
                    if isPressingBackspace {
                        isPressingBackspace = false
                        engine.endBackspace()
                    }
                }
        )
        .help("Tap ⌫ to step back / delete · Hold ⌫ to reset phrase")
    }
}

private struct TimedSymbolKeycap: View {
    let symbol: MorseSymbol
    let shortcutLabel: String
    let title: String
    let isActive: Bool
    let colorScheme: ColorScheme
    let action: () -> Void

    private var color: Color {
        MorseTheme.symbolColor(symbol)
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(symbol.displayGlyph)
                    .font(.system(size: symbol == .dit ? 28 : 20, weight: .black, design: .rounded))
                    .foregroundStyle(isActive ? .white : color)
                    .frame(height: 24)

                HStack(spacing: 4) {
                    Text(title)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(isActive ? .white.opacity(0.95) : MorseTheme.inkPrimary(colorScheme))

                    Text(shortcutLabel)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(isActive ? .white.opacity(0.85) : MorseTheme.inkSecondary(colorScheme))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(isActive ? Color.white.opacity(0.2) : MorseTheme.recessedBackground(colorScheme))
                        )
                }
            }
            .frame(width: 78, height: 60)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isActive ? color : MorseTheme.surfaceBackground(colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        isActive ? color : color.opacity(0.45),
                        lineWidth: isActive ? 2.0 : 1.3
                    )
            )
            .shadow(color: Color.black.opacity(isActive ? 0.02 : (colorScheme == .dark ? 0.2 : 0.06)), radius: 3, y: isActive ? 0 : 2)
            .offset(y: isActive ? 1.5 : 0)
            .animation(.easeOut(duration: 0.08), value: isActive)
        }
        .buttonStyle(.plain)
        .help("Emit timed \(title) (\(shortcutLabel))")
    }
}
