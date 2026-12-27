import SwiftUI
import AVFoundation
import Speech

// Live voice: British Jarvis voice out, speech recognition in.
// Mic turns itself off after 3 seconds of silence.
@MainActor
final class SpeechManager: NSObject, ObservableObject {
    static let shared = SpeechManager()

    @Published var isListening = false
    @Published var isSpeaking = false
    @Published var transcript = ""
    @Published var level: CGFloat = 0
    @Published var status = "Tap the mic and talk to Jarvis."

    private let synthesizer = AVSpeechSynthesizer()
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-GB"))
    private var audioEngine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silenceTimer: Timer?
    private var lastHeard = Date()

    nonisolated override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, rate: Float = 0.5) {
        let clean = JarvisText.clean(text)
        guard !clean.isEmpty else { return }
        stop()
        let utterance = AVSpeechUtterance(string: String(clean.prefix(900)))
        utterance.voice = AVSpeechSynthesisVoice(language: "en-GB")
        utterance.rate = min(max(rate, 0.35), 0.65)
        utterance.pitchMultiplier = 0.92
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    func start() {
        guard !isListening else { return }
        stopSpeaking()
        transcript = ""
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            Task { @MainActor in
                guard let self else { return }
                guard auth == .authorized else {
                    self.status = "Speech permission is off. Turn it on in Settings, Privacy and Security, Speech Recognition, Jarvis."
                    return
                }
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    Task { @MainActor in
                        guard granted else {
                            self.status = "Microphone permission is off. Turn it on in Settings, Privacy and Security, Microphone, Jarvis."
                            return
                        }
                        self.beginListening()
                    }
                }
            }
        }
    }

    private func beginListening() {
        guard let recognizer, recognizer.isAvailable else {
            status = "Speech recognition is not available right now."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let engine = AVAudioEngine()
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            request = req
            audioEngine = engine

            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                req.append(buffer)
                let rms = SpeechManager.rms(buffer)
                Task { @MainActor in
                    guard let self else { return }
                    self.level = min(1, CGFloat(rms) * 18)
                    if rms > 0.012 { self.lastHeard = Date() }
                }
            }
            engine.prepare()
            try engine.start()
            isListening = true
            lastHeard = Date()
            status = "Listening... speak now. I stop after 3 seconds of silence."
            startSilenceWatch()

            task = recognizer.recognitionTask(with: req) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                        self.lastHeard = Date()
                        if result.isFinal { self.stop() }
                    }
                    if error != nil { self.stop() }
                }
            }
        } catch {
            status = "Mic could not start: \(error.localizedDescription)"
            stop()
        }
    }

    private func startSilenceWatch() {
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isListening else { return }
                if Date().timeIntervalSince(self.lastHeard) >= 3.0 {
                    self.stop()
                    self.status = self.transcript.isEmpty
                        ? "I heard nothing, so the mic is off. Tap it when you are ready."
                        : "Got it. Tap Ask Jarvis, or tap the mic to add more."
                }
            }
        }
    }

    func stop() {
        silenceTimer?.invalidate()
        silenceTimer = nil
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        if let engine = audioEngine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        audioEngine = nil
        isListening = false
        level = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private nonisolated static func rms(_ buffer: AVAudioPCMBuffer) -> Float {
        guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return 0 }
        let frames = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<frames {
            let v = channels[0][i]
            sum += v * v
        }
        return sqrt(sum / Float(frames))
    }
}

extension SpeechManager: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}

// Smooth voice wave bars.
struct VoiceWave: View {
    var level: CGFloat
    var active: Bool
    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 4) {
                ForEach(0..<28, id: \.self) { i in
                    let wave = active
                        ? 0.25 + 0.75 * abs(sin(t * 5 + Double(i) * 0.55)) * Double(max(level, 0.18))
                        : 0.12 + 0.05 * abs(sin(t * 1.6 + Double(i) * 0.4))
                    Capsule()
                        .fill(JarvisTheme.bright.opacity(active ? 0.95 : 0.45))
                        .frame(width: 4, height: CGFloat(8 + 54 * wave))
                }
            }
            .frame(height: 72)
            .animation(.easeOut(duration: 0.12), value: level)
        }
    }
}

struct LiveView: View {
    @EnvironmentObject var store: JarvisStore
    @StateObject private var speech = SpeechManager()
    @State private var lastReply = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                OrbView(thinking: store.thinking, size: 170)
                    .padding(.top, 18)
                Text(store.thinking ? "Thinking..." : (speech.isSpeaking ? "Jarvis is speaking" : "Live"))
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.white)
                VoiceWave(level: speech.level, active: speech.isListening || speech.isSpeaking)
                Text(speech.status)
                    .font(.subheadline)
                    .foregroundColor(JarvisTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                if !speech.transcript.isEmpty {
                    Text(speech.transcript)
                        .foregroundColor(.white)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(JarvisTheme.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 18)
                }
                if !lastReply.isEmpty {
                    Text(lastReply)
                        .foregroundColor(JarvisTheme.bright)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(JarvisTheme.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 18)
                }
                HStack(spacing: 14) {
                    Button {
                        if speech.isListening { speech.stop() } else { speech.start() }
                    } label: {
                        Label(speech.isListening ? "Stop mic" : "Talk",
                              systemImage: speech.isListening ? "mic.slash.fill" : "mic.fill")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding(.horizontal, 22).padding(.vertical, 14)
                            .background(speech.isListening ? Color.red : JarvisTheme.accent)
                            .clipShape(Capsule())
                    }
                    Button {
                        ask()
                    } label: {
                        Label("Ask Jarvis", systemImage: "paperplane.fill")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding(.horizontal, 22).padding(.vertical, 14)
                            .background(JarvisTheme.panelLight)
                            .clipShape(Capsule())
                    }
                    .disabled(speech.transcript.trimmingCharacters(in: .whitespaces).isEmpty || store.thinking)
                }
                if speech.isSpeaking {
                    Button("Stop voice") { speech.stopSpeaking() }
                        .foregroundColor(JarvisTheme.muted)
                }
                Text("Brain: \(store.brain.label). Change it in Chat or Settings.")
                    .font(.caption)
                    .foregroundColor(JarvisTheme.muted)
            }
            .padding(.bottom, 28)
        }
        .background(JarvisTheme.navy.ignoresSafeArea())
    }

    private func ask() {
        let text = speech.transcript
        speech.stop()
        speech.transcript = ""
        Task { @MainActor in
            let reply = await store.send(text)
            lastReply = reply
            speech.speak(reply, rate: Float(store.voiceRate))
        }
    }
}
