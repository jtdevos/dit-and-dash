import AppKit
import SwiftUI

/// Telegraph paper-tape strip displaying the phrase typed so far,
/// the live in-progress letter, playback/copy actions, and optional practice prompt.
struct PhraseTapeView: View {
    let engine: MorseEngine
    @Environment(\.colorScheme) private var colorScheme
    @State private var copiedRecently = false

    var body: some View {
        VStack(spacing: 8) {
            // Optional unobtrusive Practice Prompt bar
            if let word = engine.practiceWord {
                practiceChipRow(word: word)
            }

            // Paper-tape tray
            HStack(spacing: 12) {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            if engine.phraseTokens.isEmpty && engine.currentPath.isEmpty {
                                Text("Tap dots & dashes to stamp letters onto the tape...")
                                    .font(.system(size: 15.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(MorseTheme.inkSecondary(colorScheme).opacity(0.75))
                                    .padding(.leading, 6)
                            }

                            ForEach(engine.phraseTokens) { token in
                                if token.isSpace {
                                    // Clean visual word gap
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(MorseTheme.inkSecondary(colorScheme).opacity(0.20))
                                        .frame(width: 2, height: 22)
                                        .padding(.horizontal, 6)
                                        .id(token.id)
                                } else {
                                    StampedLetterTile(
                                        token: token,
                                        isPlaying: engine.playingTokenID == token.id,
                                        colorScheme: colorScheme
                                    )
                                    .id(token.id)
                                    .transition(.asymmetric(
                                        insertion: .scale(scale: 0.75).combined(with: .opacity),
                                        removal: .opacity
                                    ))
                                }
                            }

                            // Live in-progress letter tile
                            if !engine.currentPath.isEmpty {
                                PendingLetterTile(
                                    character: engine.currentCharacter,
                                    path: engine.currentPath,
                                    commitProgress: engine.commitProgress,
                                    colorScheme: colorScheme
                                )
                                .id("LIVE_TILE")
                                .transition(.scale(scale: 0.85).combined(with: .opacity))
                            }

                            Color.clear
                                .frame(width: 4, height: 1)
                                .id("TAPE_END")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .animation(.spring(response: 0.25, dampingFraction: 0.78), value: engine.phraseTokens)
                        .animation(.easeOut(duration: 0.16), value: engine.currentPath)
                    }
                    .onChange(of: engine.phraseTokens.count) { _, _ in
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo("TAPE_END", anchor: .trailing)
                        }
                    }
                    .onChange(of: engine.currentPath) { _, _ in
                        withAnimation(.easeOut(duration: 0.15)) {
                            proxy.scrollTo("TAPE_END", anchor: .trailing)
                        }
                    }
                }
                .frame(minHeight: 62)

                // Right-side tape controls (Play Phrase & Copy)
                if !engine.phraseTokens.isEmpty {
                    HStack(spacing: 8) {
                        Button {
                            engine.playPhrase()
                        } label: {
                            Image(systemName: engine.isPlayingBack ? "stop.fill" : "play.fill")
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 32, height: 32)
                                .background(
                                    engine.isPlayingBack
                                        ? MorseTheme.ditColor.opacity(0.2)
                                        : MorseTheme.surfaceBackground(colorScheme)
                                )
                                .foregroundStyle(engine.isPlayingBack ? MorseTheme.ditColor : MorseTheme.inkPrimary(colorScheme))
                                .clipShape(Circle())
                                .overlay(Circle().stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help(engine.isPlayingBack ? "Stop playback" : "Play back phrase in Morse")

                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(engine.phraseString.trimmingCharacters(in: .whitespaces), forType: .string)
                            copiedRecently = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                                copiedRecently = false
                            }
                        } label: {
                            Image(systemName: copiedRecently ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 32, height: 32)
                                .background(MorseTheme.surfaceBackground(colorScheme))
                                .foregroundStyle(copiedRecently ? MorseTheme.successColor : MorseTheme.inkSecondary(colorScheme))
                                .clipShape(Circle())
                                .overlay(Circle().stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help("Copy phrase")
                    }
                    .padding(.trailing, 10)
                    .transition(.opacity)
                }
            }
            .background(MorseTheme.recessedBackground(colorScheme))
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1)
            )
        }
    }

    private func practiceChipRow(word: String) -> some View {
        let chars = Array(word.uppercased())
        let matched = engine.practiceMatchedCount

        return HStack(spacing: 10) {
            Text("TRY TAPPING")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(MorseTheme.inkSecondary(colorScheme))

            HStack(spacing: 5) {
                ForEach(Array(chars.enumerated()), id: \.offset) { idx, ch in
                    let isDone = idx < matched
                    let isNext = idx == matched
                    Text(String(ch))
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(
                            isDone ? .white : (isNext ? MorseTheme.ditColor : MorseTheme.inkPrimary(colorScheme))
                        )
                        .frame(width: 26, height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(
                                    isDone
                                        ? MorseTheme.successColor
                                        : (isNext ? MorseTheme.ditColor.opacity(0.15) : MorseTheme.surfaceBackground(colorScheme))
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(
                                    isNext ? MorseTheme.ditColor.opacity(0.6) : MorseTheme.subtleBorder(colorScheme),
                                    lineWidth: 1
                                )
                        )
                }
            }

            Button {
                engine.nextPracticeWord()
            } label: {
                Image(systemName: "arrow.trianglehead.2.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
                    .padding(4)
            }
            .buttonStyle(.plain)
            .help("Another word")

            Spacer()

            Button {
                engine.practiceWord = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(MorseTheme.inkSecondary(colorScheme).opacity(0.7))
                    .padding(4)
            }
            .buttonStyle(.plain)
            .help("Hide practice prompt")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(MorseTheme.surfaceBackground(colorScheme).opacity(0.75))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1))
    }
}

private struct StampedLetterTile: View {
    let token: PhraseToken
    let isPlaying: Bool
    let colorScheme: ColorScheme

    var body: some View {
        let accent = MorseTheme.dit(colorScheme)
        let isDark = colorScheme == .dark
        VStack(spacing: 1) {
            Text(String(token.character))
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(isPlaying ? (isDark ? Color(red: 0.05, green: 0.06, blue: 0.08) : .white) : MorseTheme.inkPrimary(colorScheme))

            Text(token.codeGlyphs)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(isPlaying ? (isDark ? Color(red: 0.05, green: 0.06, blue: 0.08).opacity(0.85) : .white.opacity(0.92)) : MorseTheme.inkSecondary(colorScheme))
                .lineLimit(1)
        }
        .frame(minWidth: 42, minHeight: 46)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isPlaying ? accent : MorseTheme.surfaceBackground(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(
                    isPlaying ? accent : MorseTheme.subtleBorder(colorScheme),
                    lineWidth: isPlaying ? 1.6 : 1
                )
        )
        .shadow(color: isPlaying && isDark ? accent.opacity(0.30) : .clear, radius: 5)
        .scaleEffect(isPlaying ? 1.08 : 1.0)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPlaying)
    }
}

private struct PendingLetterTile: View {
    let character: Character?
    let path: [MorseSymbol]
    let commitProgress: Double
    let colorScheme: ColorScheme

    var body: some View {
        let accent = path.last.map { MorseTheme.symbolColor($0, colorScheme) } ?? MorseTheme.dit(colorScheme)
        let isDark = colorScheme == .dark

        VStack(spacing: 2) {
            Text(character.map(String.init) ?? "?")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(character != nil ? accent : MorseTheme.inkSecondary(colorScheme))

            HStack(spacing: 2) {
                ForEach(Array(path.enumerated()), id: \.offset) { _, sym in
                    Text(sym.displayGlyph)
                        .font(.system(size: 12.5, weight: .black, design: .monospaced))
                        .foregroundStyle(MorseTheme.symbolColor(sym, colorScheme))
                }
            }

            // Tiny bottom progress bar showing time until auto-commit
            GeometryReader { g in
                Capsule()
                    .fill(accent.opacity(0.22))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(accent)
                            .frame(width: g.size.width * CGFloat(commitProgress))
                    }
            }
            .frame(height: 3)
        }
        .frame(minWidth: 46, minHeight: 46)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(accent.opacity(isDark ? 0.16 : 0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(accent.opacity(isDark ? 0.78 : 0.55), style: StrokeStyle(lineWidth: 1.3, dash: [4, 3]))
        )
        .shadow(color: isDark ? accent.opacity(0.18) : .clear, radius: 4)
    }
}
