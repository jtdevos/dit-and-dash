import AVFoundation
import Foundation
import os

/// Click-free real-time CW telegraph sidetone synthesizer using AVAudioEngine.
/// Supports instant manual keying (press/release), timed pulses, and subtle tactile UI clicks.
public final class MorseAudioEngine: @unchecked Sendable {
    private struct SynthState {
        var isToneOn: Bool = false
        var isMuted: Bool = false
        var frequency: Double = 620.0
        var volume: Float = 0.22
        var phase: Double = 0.0
        var envelope: Float = 0.0

        // Short soft chime/tick when a letter commits
        var chimeSamplesRemaining: Int = 0
        var chimeTotalSamples: Int = 1
        var chimePhase: Double = 0.0
        var chimeFreq: Double = 1040.0
    }

    private let state = OSAllocatedUnfairLock(initialState: SynthState())
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var isStarted = false

    public init() {
        setupAudioGraph()
    }

    private func setupAudioGraph() {
        let outputFormat = engine.outputNode.inputFormat(forBus: 0)
        let sampleRate = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 44100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return
        }

        let stateLock = self.state
        let sr = sampleRate
        // 6ms smooth ramp eliminates audio clicks/pops on key press & release
        let rampStep = Float(1.0 / (0.006 * sr))

        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let buffer = ablPointer.first,
                  let data = buffer.mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }

            stateLock.withLockUnchecked { s in
                let twoPiOverSR = (2.0 * Double.pi) / sr
                let freq = s.frequency
                let muted = s.isMuted
                let targetEnv: Float = (s.isToneOn && !muted) ? 1.0 : 0.0
                let vol = s.volume

                for frame in 0..<Int(frameCount) {
                    // Smooth envelope ramp
                    if s.envelope < targetEnv {
                        s.envelope = min(targetEnv, s.envelope + rampStep)
                    } else if s.envelope > targetEnv {
                        s.envelope = max(targetEnv, s.envelope - rampStep)
                    }

                    var sample: Float = 0.0

                    if s.envelope > 0.0001 {
                        // Warm telegraph sine with a touch of 2nd harmonic
                        let fundamental = sin(s.phase)
                        let harmonic = sin(s.phase * 2.0) * 0.06
                        sample += Float(fundamental + harmonic) * s.envelope * vol
                        s.phase += freq * twoPiOverSR
                        if s.phase >= 2.0 * Double.pi {
                            s.phase -= 2.0 * Double.pi
                        }
                    } else if !s.isToneOn {
                        s.phase = 0.0
                    }

                    // Subtle commit chime
                    if s.chimeSamplesRemaining > 0 && !muted {
                        let progress = 1.0 - (Double(s.chimeSamplesRemaining) / Double(max(1, s.chimeTotalSamples)))
                        let attack = min(1.0, progress * 12.0)
                        let decay = pow(1.0 - progress, 2.4)
                        let chimeAmp = Float(attack * decay) * (vol * 0.35)
                        sample += Float(sin(s.chimePhase)) * chimeAmp
                        s.chimePhase += s.chimeFreq * twoPiOverSR
                        if s.chimePhase >= 2.0 * Double.pi {
                            s.chimePhase -= 2.0 * Double.pi
                        }
                        s.chimeSamplesRemaining -= 1
                    }

                    data[frame] = sample
                }
            }

            return noErr
        }

        self.sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.prepare()
    }

    private func ensureRunning() {
        guard !isStarted else { return }
        do {
            try engine.start()
            isStarted = true
        } catch {
            // Gracefully ignore audio start failures (e.g. headless test environments)
        }
    }

    public func setTone(active: Bool) {
        if active {
            ensureRunning()
        }
        state.withLock { $0.isToneOn = active }
    }

    public func setMuted(_ muted: Bool) {
        state.withLock { $0.isMuted = muted }
    }

    public func setFrequency(_ hz: Double) {
        state.withLock { $0.frequency = hz }
    }

    /// Plays a gentle, short harmonic tick when a letter snaps onto the phrase tape.
    public func playCommitTick(isSuccess: Bool = true) {
        ensureRunning()
        let sampleRate = engine.outputNode.inputFormat(forBus: 0).sampleRate
        let sr = sampleRate > 0 ? sampleRate : 44100.0
        let duration = isSuccess ? 0.055 : 0.08
        let samples = Int(sr * duration)
        state.withLock { s in
            s.chimeFreq = isSuccess ? 987.77 : 310.0 // B5 gentle tick or low D#4 soft thud
            s.chimeTotalSamples = samples
            s.chimeSamplesRemaining = samples
            s.chimePhase = 0.0
        }
    }

    public func stop() {
        state.withLock { $0.isToneOn = false }
        if isStarted {
            engine.stop()
            isStarted = false
        }
    }
}
