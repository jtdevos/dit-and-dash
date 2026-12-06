import AppKit
import SwiftUI

struct ContentView: View {
    @Bindable var engine: MorseEngine
    @Binding var isDarkMode: Bool
    @Environment(\.colorScheme) private var colorScheme
    @State private var eventMonitor: Any? = nil

    var body: some View {
        VStack(spacing: 14) {
            headerBar

            PhraseTapeView(engine: engine)

            MorseTreeView(engine: engine)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            TelegraphConsoleView(engine: engine)
        }
        .padding(18)
        .frame(minWidth: 940, idealWidth: 1120, minHeight: 680, idealHeight: 780)
        .background(MorseTheme.paperBackground(colorScheme))
        .onAppear {
            installKeyboardMonitor()
        }
        .onDisappear {
            removeKeyboardMonitor()
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack(spacing: 14) {
            // App identity
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(MorseTheme.brassColor.opacity(colorScheme == .dark ? 0.25 : 0.16))
                        .frame(width: 32, height: 32)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(MorseTheme.brassColor.opacity(0.45), lineWidth: 1)
                        )
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(MorseTheme.brassColor)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Dit & Dash")
                        .font(.system(size: 19, weight: .heavy, design: .rounded))
                        .foregroundStyle(MorseTheme.inkPrimary(colorScheme))
                    Text("Interactive Morse Code Tree")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
                }
            }

            Spacer()

            // Compact controls cluster
            HStack(spacing: 10) {
                // Practice word toggle
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        engine.togglePracticeMode()
                    }
                } label: {
                    Label("Prompts", systemImage: engine.practiceWord != nil ? "sparkles" : "sparkle")
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(
                            engine.practiceWord != nil
                                ? MorseTheme.dit(colorScheme)
                                : MorseTheme.inkSecondary(colorScheme)
                        )
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(
                                    engine.practiceWord != nil
                                        ? MorseTheme.dit(colorScheme).opacity(colorScheme == .dark ? 0.16 : 0.11)
                                        : MorseTheme.surfaceBackground(colorScheme)
                                )
                        )
                        .overlay(
                            Capsule()
                                .stroke(
                                    engine.practiceWord != nil ? MorseTheme.dit(colorScheme).opacity(0.42) : MorseTheme.subtleBorder(colorScheme),
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(.plain)
                .help("Toggle playful word prompts")

                // + Digits (5th level) toggle
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        engine.showDigits.toggle()
                    }
                } label: {
                    Text("+ Digits 0–9")
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(
                            engine.showDigits
                                ? MorseTheme.dah(colorScheme)
                                : MorseTheme.inkSecondary(colorScheme)
                        )
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(
                                    engine.showDigits
                                        ? MorseTheme.dah(colorScheme).opacity(colorScheme == .dark ? 0.16 : 0.11)
                                        : MorseTheme.surfaceBackground(colorScheme)
                                )
                        )
                        .overlay(
                            Capsule()
                                .stroke(
                                    engine.showDigits ? MorseTheme.dah(colorScheme).opacity(0.42) : MorseTheme.subtleBorder(colorScheme),
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(.plain)
                .help("Show 5th tree level for digits 0–9")

                // Speed (WPM) pill
                HStack(spacing: 6) {
                    Text("\(Int(engine.wpm)) WPM")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
                        .frame(width: 58, alignment: .trailing)

                    Slider(value: $engine.wpm, in: 6...22, step: 1)
                        .controlSize(.small)
                        .frame(width: 82)
                        .tint(MorseTheme.brassColor)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(MorseTheme.surfaceBackground(colorScheme))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1))
                .help("Adjust telegraph speed (Words Per Minute)")

                // Audio mute toggle
                Button {
                    engine.isMuted.toggle()
                } label: {
                    Image(systemName: engine.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(engine.isMuted ? MorseTheme.dangerColor : MorseTheme.inkPrimary(colorScheme))
                        .frame(width: 34, height: 32)
                        .background(MorseTheme.surfaceBackground(colorScheme))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(engine.isMuted ? "Unmute sidetone" : "Mute sidetone")

                // Dark / Light mode toggle
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        isDarkMode.toggle()
                    }
                } label: {
                    Image(systemName: isDarkMode ? "moon.stars.fill" : "sun.max.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(MorseTheme.brass(colorScheme))
                        .frame(width: 34, height: 32)
                        .background(MorseTheme.surfaceBackground(colorScheme))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(isDarkMode ? "Switch to Light Mode (⌘T)" : "Switch to Dark Mode (⌘T)")
            }
        }
    }

    // MARK: - Low-Latency macOS Keyboard Monitor

    private func installKeyboardMonitor() {
        removeKeyboardMonitor()
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
            // Preserve standard system shortcuts (Cmd+Q, Cmd+W, Cmd+C, etc.)
            let disallowed: NSEvent.ModifierFlags = [.command, .control, .option]
            if !event.modifierFlags.intersection(disallowed).isEmpty {
                return event
            }

            let keyCode = event.keyCode
            let chars = event.charactersIgnoringModifiers ?? ""

            if event.type == .keyDown {
                // Spacebar -> Manual Morse Key down
                if keyCode == 49 {
                    if !event.isARepeat {
                        engine.beginManualKey()
                    }
                    return nil
                }

                // Period (.) -> Appropriately timed Dit
                if chars == "." {
                    if !event.isARepeat {
                        engine.emitTimedSymbol(.dit)
                    }
                    return nil
                }

                // Hyphen (-) -> Appropriately timed Dah
                if chars == "-" || chars == "–" {
                    if !event.isARepeat {
                        engine.emitTimedSymbol(.dah)
                    }
                    return nil
                }

                // Backspace / Delete -> Short press undo, long press reset phrase
                if keyCode == 51 || keyCode == 117 {
                    if !event.isARepeat {
                        engine.beginBackspace()
                    }
                    return nil
                }

                // Return / Enter -> Commit letter or insert word space
                if keyCode == 36 || keyCode == 76 {
                    if !event.isARepeat {
                        engine.insertWordSpace()
                    }
                    return nil
                }

                // Escape -> Stop playback or step back to root
                if keyCode == 53 {
                    engine.stopPlaybackIfNeeded()
                    if !engine.currentPath.isEmpty {
                        engine.commitCurrentLetterNow()
                    }
                    return nil
                }
            } else if event.type == .keyUp {
                if keyCode == 49 {
                    engine.endManualKey()
                    return nil
                }
                if keyCode == 51 || keyCode == 117 {
                    engine.endBackspace()
                    return nil
                }
            }

            return event
        }
    }

    private func removeKeyboardMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}
