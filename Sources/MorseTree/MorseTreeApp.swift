import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure the app behaves as a regular foreground GUI app even when launched via `swift run`.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct MorseTreeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var engine = MorseEngine()
    @AppStorage("isDarkMode") private var isDarkMode: Bool = true

    var body: some Scene {
        WindowGroup("Dit & Dash — Morse Tree") {
            ContentView(engine: engine, isDarkMode: $isDarkMode)
                .preferredColorScheme(isDarkMode ? .dark : .light)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1120, height: 780)
        .commands {
            CommandMenu("Telegraph") {
                Button("Play Phrase") {
                    engine.playPhrase()
                }
                .keyboardShortcut("p", modifiers: [.command])

                Button("Clear Phrase") {
                    engine.resetPhrase()
                }
                .keyboardShortcut(.delete, modifiers: [.command])

                Divider()

                Button("Toggle Digits (0–9)") {
                    engine.showDigits.toggle()
                }
                .keyboardShortcut("d", modifiers: [.command])

                Button(engine.isMuted ? "Unmute Sidetone" : "Mute Sidetone") {
                    engine.isMuted.toggle()
                }
                .keyboardShortcut("m", modifiers: [.command])

                Button(isDarkMode ? "Switch to Light Mode" : "Switch to Dark Mode") {
                    isDarkMode.toggle()
                }
                .keyboardShortcut("t", modifiers: [.command])
            }
        }
    }
}
