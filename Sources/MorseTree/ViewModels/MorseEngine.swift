import Foundation
import Observation
import SwiftUI

/// Main state machine for the Morse Tree toy.
/// Handles manual keying, timed dit/dah emission, short/long-press backspace,
/// tree narrowing, auto-commit timing, phrase playback, and gentle whimsy.
@MainActor
@Observable
public final class MorseEngine {
    // MARK: - Tree & Phrase State

    /// Current sequence of dits and dahs being entered (path from root).
    public private(set) var currentPath: [MorseSymbol] = []

    /// Committed characters in the current phrase.
    public private(set) var phraseTokens: [PhraseToken] = []

    /// Whether to show the 5th level (digits 0-9) in the tree.
    public var showDigits: Bool = false

    /// Words-per-minute timing speed (controls dit/dah length & auto-commit pace).
    public var wpm: Double = 11.0

    /// Tone frequency in Hz.
    public var toneFrequency: Double = 620.0 {
        didSet { audio.setFrequency(toneFrequency) }
    }

    /// Mute audio toggle.
    public var isMuted: Bool = false {
        didSet { audio.setMuted(isMuted) }
    }

    // MARK: - Live Visual Feedback State

    /// True while manual key (Spacebar or mouse) is physically held down.
    public private(set) var isManualKeyDown: Bool = false

    /// True whenever the telegraph lamp should glow (manual key, timed dit/dah, or playback).
    public private(set) var isSignalActive: Bool = false

    /// Currently active timed symbol (for highlighting the . or - keycaps).
    public private(set) var activeTimedSymbol: MorseSymbol? = nil

    /// Current hold duration in seconds for the manual key (drives the live dit/dah gauge).
    public private(set) var manualHoldDuration: TimeInterval = 0.0

    /// Countdown progress (0 -> 1) showing when the current letter will auto-commit.
    public private(set) var commitProgress: Double = 0.0

    /// Backspace hold progress (0 -> 1) for long-press phrase reset.
    public private(set) var backspaceHoldProgress: Double = 0.0
    public private(set) var isBackspaceHeld: Bool = false

    /// Increments on every step down the tree to trigger an edge-spark animation.
    public private(set) var lastStepID: UUID = UUID()
    public private(set) var lastSteppedEdge: (from: String, to: String, symbol: MorseSymbol)? = nil

    /// Triggers a gentle shake when user taps past the end of the tree or an unassigned branch.
    public private(set) var offMapShakeCount: Int = 0

    /// Currently highlighted token during phrase playback.
    public private(set) var playingTokenID: UUID? = nil
    public private(set) var isPlayingBack: Bool = false

    /// Playful micro-caption shown below the console.
    public private(set) var statusWhisper: String = "Hold Space to key  ·  tap . or -  ·  hold ⌫ to clear"

    // MARK: - Optional Practice Word

    public var practiceWord: String? = "SOS"
    public private(set) var practiceCelebrationCount: Int = 0
    private var practiceWordIndex: Int = 0

    // MARK: - Audio & Timers

    private let audio: MorseAudioEngine
    private var manualKeyStart: Date? = nil
    private var manualHoldTimer: Timer? = nil

    private var commitTask: Task<Void, Never>? = nil
    private var wordSpaceTask: Task<Void, Never>? = nil
    private var timedToneTask: Task<Void, Never>? = nil
    private var playbackTask: Task<Void, Never>? = nil

    private var backspaceTimer: Timer? = nil
    private var backspaceStart: Date? = nil
    private var backspaceTriggeredReset: Bool = false
    private let backspaceResetThreshold: TimeInterval = 0.65

    // MARK: - Computed Properties

    /// Standard PARIS dit duration in seconds (at 11 WPM ≈ 0.109s).
    public var ditDuration: TimeInterval {
        1.2 / max(5.0, wpm)
    }

    /// Standard dah duration (3 dits).
    public var dahDuration: TimeInterval {
        ditDuration * 3.0
    }

    /// Threshold separating a manual dit from a manual dah (2 dits).
    public var dahThreshold: TimeInterval {
        ditDuration * 2.0
    }

    /// Inter-letter auto-commit pause (generous enough to read the tree comfortably).
    public var commitDelay: TimeInterval {
        max(0.68, ditDuration * 5.2)
    }

    /// Inter-word auto-space pause after a letter commits.
    public var wordSpaceDelay: TimeInterval {
        max(1.25, ditDuration * 9.0)
    }

    public var maxDepth: Int {
        showDigits ? 5 : 4
    }

    public var treeNodes: [MorseNode] {
        MorseTreeData.nodes(maxDepth: maxDepth)
    }

    public var currentNodeID: String {
        currentPath.isEmpty ? "ROOT" : currentPath.map(\.rawValue).joined()
    }

    public var currentCharacter: Character? {
        MorseTreeData.character(for: currentPath)
    }

    public var isOffMap: Bool {
        guard !currentPath.isEmpty else { return false }
        let nodes = treeNodes
        return !nodes.contains(where: { $0.path == currentPath })
    }

    public var phraseString: String {
        String(phraseTokens.map(\.character))
    }

    /// Live preview of whether the current manual hold is a dit or dah.
    public var liveManualSymbol: MorseSymbol {
        manualHoldDuration >= dahThreshold ? .dah : .dit
    }

    /// Ratio (0..1+) of current manual hold relative to the dah threshold.
    public var manualHoldRatio: Double {
        min(1.5, manualHoldDuration / max(0.05, dahThreshold))
    }

    /// Number of valid letters/digits still reachable from the current position.
    public var reachableCharacterCount: Int {
        treeNodes.filter { node in
            node.character != nil && MorseTreeData.isReachable(node.path, from: currentPath)
        }.count
    }

    /// Progress of the optional practice word (how many trailing letters match the prefix of `practiceWord`).
    public var practiceMatchedCount: Int {
        guard let target = practiceWord?.uppercased(), !target.isEmpty else { return 0 }
        let typed = phraseString.uppercased().filter { !$0.isWhitespace }
        if typed.hasSuffix(target) { return target.count }
        for len in stride(from: min(typed.count, target.count), through: 1, by: -1) {
            if typed.suffix(len) == target.prefix(len) {
                return len
            }
        }
        return 0
    }

    // MARK: - Init

    public init(audio: MorseAudioEngine = MorseAudioEngine()) {
        self.audio = audio
        self.audio.setFrequency(toneFrequency)
        self.audio.setMuted(isMuted)
    }

    // MARK: - Manual Key Controls (Spacebar or Mouse Hold)

    public func beginManualKey() {
        guard !isManualKeyDown else { return }
        stopPlaybackIfNeeded()
        cancelPendingCommitAndSpace()
        timedToneTask?.cancel()
        activeTimedSymbol = nil

        isManualKeyDown = true
        isSignalActive = true
        manualKeyStart = Date()
        manualHoldDuration = 0.0
        audio.setTone(active: true)

        manualHoldTimer?.invalidate()
        manualHoldTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let start = self.manualKeyStart, self.isManualKeyDown else { return }
                self.manualHoldDuration = Date().timeIntervalSince(start)
            }
        }
    }

    public func endManualKey() {
        guard isManualKeyDown else { return }
        let elapsed = manualKeyStart.map { Date().timeIntervalSince($0) } ?? 0.0

        isManualKeyDown = false
        isSignalActive = false
        manualKeyStart = nil
        manualHoldTimer?.invalidate()
        manualHoldTimer = nil
        manualHoldDuration = 0.0
        audio.setTone(active: false)

        let symbol: MorseSymbol = elapsed >= dahThreshold ? .dah : .dit
        appendSymbol(symbol, commitAfterDelay: 0.0)
    }

    // MARK: - Timed Dit (.) and Dah (-) Emission

    public func emitTimedSymbol(_ symbol: MorseSymbol) {
        guard !isManualKeyDown else { return }
        stopPlaybackIfNeeded()
        cancelPendingCommitAndSpace()

        let toneDuration = symbol.units * ditDuration

        // Advance the tree immediately for crisp responsiveness
        appendSymbol(symbol, commitAfterDelay: toneDuration)

        // Emit appropriately timed audio & lamp pulse
        timedToneTask?.cancel()
        activeTimedSymbol = symbol
        isSignalActive = true
        audio.setTone(active: true)

        timedToneTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(toneDuration * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            if !self.isManualKeyDown {
                self.audio.setTone(active: false)
                self.isSignalActive = false
            }
            self.activeTimedSymbol = nil
        }
    }

    // MARK: - Backspace (Short Press = Undo / Delete, Long Press = Reset Phrase)

    public func beginBackspace() {
        guard !isBackspaceHeld else { return }
        stopPlaybackIfNeeded()
        isBackspaceHeld = true
        backspaceTriggeredReset = false
        backspaceStart = Date()
        backspaceHoldProgress = 0.0

        backspaceTimer?.invalidate()
        backspaceTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let start = self.backspaceStart, self.isBackspaceHeld else { return }
                let elapsed = Date().timeIntervalSince(start)
                let progress = min(1.0, elapsed / self.backspaceResetThreshold)
                self.backspaceHoldProgress = progress
                if progress >= 1.0 && !self.backspaceTriggeredReset {
                    self.backspaceTriggeredReset = true
                    self.resetPhrase()
                }
            }
        }
    }

    public func endBackspace() {
        guard isBackspaceHeld else { return }
        let didReset = backspaceTriggeredReset

        isBackspaceHeld = false
        backspaceStart = nil
        backspaceTimer?.invalidate()
        backspaceTimer = nil
        backspaceHoldProgress = 0.0
        backspaceTriggeredReset = false

        if !didReset {
            performShortBackspace()
        }
    }

    public func performShortBackspace() {
        stopPlaybackIfNeeded()
        cancelPendingCommitAndSpace()

        if !currentPath.isEmpty {
            currentPath.removeLast()
            if currentPath.isEmpty {
                statusWhisper = "Back at the root."
            } else {
                scheduleAutoCommit(initialWait: 0.0)
                updateWhisperForCurrentPath()
            }
        } else if !phraseTokens.isEmpty {
            phraseTokens.removeLast()
            audio.playCommitTick(isSuccess: false)
            statusWhisper = phraseTokens.isEmpty
                ? "Clean slate. Tap away!"
                : "Removed last character."
        }
    }

    public func resetPhrase() {
        stopPlaybackIfNeeded()
        cancelPendingCommitAndSpace()
        currentPath.removeAll()
        phraseTokens.removeAll()
        audio.playCommitTick(isSuccess: false)
        statusWhisper = "Fresh paper tape loaded."
    }

    // MARK: - Explicit Commit & Word Space

    public func commitCurrentLetterNow() {
        cancelPendingCommitAndSpace()
        commitCurrentPath()
    }

    public func insertWordSpace() {
        stopPlaybackIfNeeded()
        if !currentPath.isEmpty {
            commitCurrentPath()
        }
        cancelPendingCommitAndSpace()
        guard let last = phraseTokens.last, !last.isSpace else { return }
        phraseTokens.append(PhraseToken(character: " ", code: []))
        statusWhisper = "Word gap added."
    }

    // MARK: - Practice Word Helpers

    public func nextPracticeWord() {
        let words = MorseTreeData.practiceWords
        practiceWordIndex = (practiceWordIndex + 1) % words.count
        practiceWord = words[practiceWordIndex]
    }

    public func togglePracticeMode() {
        if practiceWord == nil {
            practiceWord = MorseTreeData.practiceWords[practiceWordIndex]
        } else {
            practiceWord = nil
        }
    }

    // MARK: - Interactive Tree Demo & Phrase Playback

    /// Click any node in the tree to watch & hear how to tap it!
    public func demonstrateNode(_ node: MorseNode) {
        guard !node.path.isEmpty else { return }
        stopPlaybackIfNeeded()
        cancelPendingCommitAndSpace()

        isPlayingBack = true
        currentPath = []
        let targetChar = node.character.map(String.init) ?? node.codeString
        statusWhisper = "Showing \(targetChar): \(node.codeString)"

        playbackTask = Task { [weak self] in
            guard let self else { return }
            let dit = self.ditDuration

            for symbol in node.path {
                guard !Task.isCancelled else { return }
                let fromID = self.currentNodeID
                self.currentPath.append(symbol)
                let toID = self.currentNodeID
                self.lastSteppedEdge = (from: fromID, to: toID, symbol: symbol)
                self.lastStepID = UUID()

                self.isSignalActive = true
                self.activeTimedSymbol = symbol
                self.audio.setTone(active: true)
                try? await Task.sleep(nanoseconds: UInt64(symbol.units * dit * 1_000_000_000))
                guard !Task.isCancelled else { return }

                self.audio.setTone(active: false)
                self.isSignalActive = false
                self.activeTimedSymbol = nil

                try? await Task.sleep(nanoseconds: UInt64(dit * 1_000_000_000))
            }

            try? await Task.sleep(nanoseconds: UInt64(0.65 * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self.currentPath = []
            self.isPlayingBack = false
            self.statusWhisper = "Your turn — try tapping \(targetChar)!"
        }
    }

    /// Plays back the entire current phrase in Morse audio while animating the tree & tape.
    public func playPhrase() {
        guard !phraseTokens.isEmpty else { return }
        if isPlayingBack {
            stopPlaybackIfNeeded()
            return
        }

        cancelPendingCommitAndSpace()
        currentPath = []
        isPlayingBack = true
        statusWhisper = "Transmitting phrase..."

        let tokens = phraseTokens
        playbackTask = Task { [weak self] in
            guard let self else { return }
            let dit = self.ditDuration

            for token in tokens {
                guard !Task.isCancelled else { return }
                self.playingTokenID = token.id

                if token.isSpace {
                    self.currentPath = []
                    try? await Task.sleep(nanoseconds: UInt64(dit * 4.0 * 1_000_000_000))
                    continue
                }

                self.currentPath = []
                for symbol in token.code {
                    guard !Task.isCancelled else { return }
                    let fromID = self.currentNodeID
                    self.currentPath.append(symbol)
                    let toID = self.currentNodeID
                    self.lastSteppedEdge = (from: fromID, to: toID, symbol: symbol)
                    self.lastStepID = UUID()

                    self.isSignalActive = true
                    self.activeTimedSymbol = symbol
                    self.audio.setTone(active: true)
                    try? await Task.sleep(nanoseconds: UInt64(symbol.units * dit * 1_000_000_000))
                    guard !Task.isCancelled else { return }

                    self.audio.setTone(active: false)
                    self.isSignalActive = false
                    self.activeTimedSymbol = nil

                    try? await Task.sleep(nanoseconds: UInt64(dit * 1_000_000_000))
                }

                // Inter-letter pause (2 more dits, since 1 dit already elapsed)
                try? await Task.sleep(nanoseconds: UInt64(dit * 2.5 * 1_000_000_000))
            }

            guard !Task.isCancelled else { return }
            self.playingTokenID = nil
            self.currentPath = []
            self.isPlayingBack = false
            self.statusWhisper = "Transmission complete."
        }
    }

    public func stopPlaybackIfNeeded() {
        guard isPlayingBack else { return }
        playbackTask?.cancel()
        playbackTask = nil
        playingTokenID = nil
        isPlayingBack = false
        currentPath = []
        if !isManualKeyDown {
            audio.setTone(active: false)
            isSignalActive = false
            activeTimedSymbol = nil
        }
    }

    // MARK: - Internal Tree Stepping & Commit Logic

    private func appendSymbol(_ symbol: MorseSymbol, commitAfterDelay: TimeInterval) {
        let nextPath = currentPath + [symbol]
        let fromID = currentNodeID

        // Check if this branch exists in the active tree
        let validNodes = treeNodes
        if validNodes.contains(where: { $0.path == nextPath }) {
            currentPath = nextPath
            let toID = currentNodeID
            lastSteppedEdge = (from: fromID, to: toID, symbol: symbol)
            lastStepID = UUID()
            updateWhisperForCurrentPath()
            scheduleAutoCommit(initialWait: commitAfterDelay)
        } else {
            // User went off the map (past a leaf or into an unassigned slot)
            offMapShakeCount += 1
            audio.playCommitTick(isSuccess: false)
            if currentPath.count >= maxDepth && !showDigits {
                statusWhisper = "That's a leaf! Pause to commit, or enable +Digits."
            } else {
                statusWhisper = "Uncharted branch! Pause to commit, or tap ⌫ to step back."
            }
            scheduleAutoCommit(initialWait: commitAfterDelay)
        }
    }

    private func updateWhisperForCurrentPath() {
        let remaining = reachableCharacterCount
        if let ch = currentCharacter {
            if remaining <= 1 {
                statusWhisper = "Narrowed down to \(ch)!"
            } else {
                statusWhisper = "Perched on \(ch)  ·  \(remaining) possibilities left in this branch"
            }
        } else {
            statusWhisper = "\(remaining) possibilities left in this branch..."
        }
    }

    private func cancelPendingCommitAndSpace() {
        commitTask?.cancel()
        commitTask = nil
        wordSpaceTask?.cancel()
        wordSpaceTask = nil
        commitProgress = 0.0
    }

    private func scheduleAutoCommit(initialWait: TimeInterval) {
        cancelPendingCommitAndSpace()
        guard !currentPath.isEmpty else { return }

        let totalDelay = commitDelay
        commitTask = Task { [weak self] in
            guard let self else { return }
            if initialWait > 0 {
                try? await Task.sleep(nanoseconds: UInt64(initialWait * 1_000_000_000))
                guard !Task.isCancelled else { return }
            }

            let steps = 30
            let stepDuration = totalDelay / Double(steps)
            for i in 1...steps {
                try? await Task.sleep(nanoseconds: UInt64(stepDuration * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self.commitProgress = Double(i) / Double(steps)
            }

            guard !Task.isCancelled else { return }
            self.commitCurrentPath()
        }
    }

    private func commitCurrentPath() {
        commitProgress = 0.0
        guard !currentPath.isEmpty else { return }

        if let ch = MorseTreeData.character(for: currentPath) {
            let token = PhraseToken(character: ch, code: currentPath)
            phraseTokens.append(token)
            audio.playCommitTick(isSuccess: true)
            currentPath = []

            // Check practice word completion
            if let target = practiceWord?.uppercased(), !target.isEmpty {
                let typedNoSpaces = phraseString.uppercased().filter { !$0.isWhitespace }
                if typedNoSpaces.hasSuffix(target) {
                    practiceCelebrationCount += 1
                    statusWhisper = "Nice! You tapped \"\(target)\"!"
                    let currentWord = target
                    Task { [weak self] in
                        try? await Task.sleep(nanoseconds: 1_400_000_000)
                        guard let self, self.practiceWord?.uppercased() == currentWord else { return }
                        self.nextPracticeWord()
                    }
                    scheduleWordSpace()
                    return
                }
            }

            // Check playful easter-egg whispers
            if let egg = MorseTreeData.whisper(for: phraseString) {
                statusWhisper = egg
            } else {
                statusWhisper = "Stamped \(ch) onto the tape."
            }

            scheduleWordSpace()
        } else {
            // Landed on an intermediate/unassigned node (e.g. "..--" when digits enabled)
            offMapShakeCount += 1
            audio.playCommitTick(isSuccess: false)
            currentPath = []
            statusWhisper = "No letter on that branch — try again!"
        }
    }

    private func scheduleWordSpace() {
        wordSpaceTask?.cancel()
        guard let last = phraseTokens.last, !last.isSpace else { return }

        let delay = wordSpaceDelay
        wordSpaceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            guard self.currentPath.isEmpty, !self.isManualKeyDown,
                  let lastToken = self.phraseTokens.last, !lastToken.isSpace else { return }
            self.phraseTokens.append(PhraseToken(character: " ", code: []))
        }
    }
}
