#if os(iOS) || os(watchOS)
import AVFoundation
import Foundation
import Observation

/// Reads lines aloud for the Listen button on iPhone and Watch.
/// Music is turned down and spoken audio paused only while it reads. The playback category means
/// the silent switch doesn't mute it: you asked to hear it.
@MainActor
@Observable
public final class SpeechReader: NSObject, AVSpeechSynthesizerDelegate {
    public static let shared = SpeechReader()

    /// Which exercise is being read, or nil.
    public private(set) var reading: String?

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    /// The last line queued; when it ends, the reading is over.
    @ObservationIgnored private var last: ObjectIdentifier?

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    public func read(_ id: String, lines: [String]) {
        stop()
        guard !lines.isEmpty else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? session.setActive(true)
        // The words are English, whatever the phone is set to.
        let english = AVSpeechSynthesisVoice.currentLanguageCode().hasPrefix("en")
        for line in lines {
            let utterance = AVSpeechUtterance(string: line)
            if !english { utterance.voice = AVSpeechSynthesisVoice(language: "en-US") }
            utterance.postUtteranceDelay = 0.4
            last = ObjectIdentifier(utterance)
            synthesizer.speak(utterance)
        }
        reading = id
    }

    /// Stops, but only if `id` is what's being read (or `id` is nil).
    public func stop(_ id: String? = nil) {
        guard reading != nil, id == nil || id == reading else { return }
        reading = nil
        last = nil
        synthesizer.stopSpeaking(at: .immediate)
        release()
    }

    /// Holds the reading for a moment, so the end-of-rest sound isn't talked over.
    public func makeRoom() {
        guard reading != nil, synthesizer.pauseSpeaking(at: .immediate) else { return }
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            synthesizer.continueSpeaking()
        }
    }

    /// Lets other apps' audio back up.
    private func release() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func ended(_ utterance: ObjectIdentifier) {
        if utterance == last {
            reading = nil
            last = nil
        }
        // Also after a stop, in case the audio was still busy the first time.
        if reading == nil { release() }
    }

    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let done = ObjectIdentifier(utterance)
        Task { @MainActor in self.ended(done) }
    }

    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let done = ObjectIdentifier(utterance)
        Task { @MainActor in self.ended(done) }
    }
}
#endif
