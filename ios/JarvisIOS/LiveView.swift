import SwiftUI
import AVFoundation
import Speech

// Live voice (build268): British Jarvis voice out, speech recognition in.
// Orb is purple while listening, red while thinking, bright blue otherwise.
// Mic stops after 5 seconds of SILENCE (build268): every new bit of
// recognised speech resets the silence timer, so talking longer than
// 5 seconds is never hard-cut. No loop/restart after it stops;
// saying only "ignore" (standalone command) stops it at once.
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
    static let micSilenceSeconds: TimeInterval = 5.0 // JV_MIC_5S_V207 5s of silence, reset on speech
    static let speechRMSThreshold: Float = 0.012 // JV_V220 speech-level RMS resets the silence timer
    private var activeUtteranceIDs: Set<ObjectIdentifier> = []
    private var lastSilenceReset = Date.distantPast

    nonisolated override init() {
        super.init()
        synthesizer.delegate = self
    }

    // Butler (British) included in Normal and VIP; premium named voices VIP
    // (gated in Settings/store). If the named voice is not
    // installed on this iPhone, closest British/US voice is used.
    func speak(_ text: String, rate: Float = 0.5, voiceName: String = "Butler") {
        // JV_V220: strip links/emails/codes/phones/emojis
        // before speaking, and chunk long text into queued
        // utterances instead of truncating at 900 chars, so
        // Morning Brief and long replies speak in full.
        let clean = JarvisText.speechClean(text)
        guard !clean.isEmpty else { return }
        stopSpeaking()
        stop()
        let voice: AVSpeechSynthesisVoice?
        let pitch: Float
        if voiceName != "Butler",
           let named = AVSpeechSynthesisVoice.speechVoices().first(where: {
               $0.name.localizedCaseInsensitiveContains(voiceName)
           }) {
            voice = named
            pitch = 1.0
        } else {
            voice = AVSpeechSynthesisVoice(language: "en-GB")
            pitch = 0.92
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let chunks = SpeechManager.speechChunks(clean)
        isSpeaking = !chunks.isEmpty
        for chunk in chunks {
            let utterance = AVSpeechUtterance(string: chunk)
            utterance.voice = voice
            utterance.pitchMultiplier = pitch
            utterance.rate = min(max(rate, 0.35), 0.65)
            activeUtteranceIDs.insert(ObjectIdentifier(utterance))
            synthesizer.speak(utterance)
        }
    }

    /// Split into <=limit-char chunks at sentence ends, then
    /// spaces; a single huge word is kept whole, never cut.
    /// JV_V221: a sentence end must be followed by a space,
    /// newline or the end of the text, so decimals (4.5,
    /// digit.period.digit) and abbreviations (Dr., e.g.,
    /// initials) at the boundary are never split; an earlier
    /// real sentence end is preferred instead.
    private static func speechChunks(_ text: String, limit: Int = 400) -> [String] {
        let abbreviations: Set<String> = [
            "dr", "mr", "mrs", "ms", "prof", "sr", "jr", "st",
            "vs", "approx", "dept", "fig", "no", "vol", "pp",
            "eg", "ie", "etc", "al", "jan", "feb", "mar",
            "apr", "jun", "jul", "aug", "sep", "sept", "oct",
            "nov", "dec"
        ]
        // True when the period at `dot` ends an abbreviation
        // or a single-letter initial, not a sentence.
        func isAbbreviation(_ chars: [Character], _ dot: Int) -> Bool {
            var word = ""
            var sawInternalPeriod = false
            var i = dot - 1
            while i >= 0 && (chars[i].isLetter || chars[i] == ".") {
                if chars[i] == "." {
                    sawInternalPeriod = true
                } else {
                    word = String(chars[i]) + word
                }
                i -= 1
            }
            let key = word.lowercased()
            // Empty word (period after a digit, e.g. "4.5.")
            // is a real sentence end, not an abbreviation.
            // Initialisms with internal periods (U.S.A.,
            // Ph.D.) count as abbreviations too.
            return !key.isEmpty && (key.count == 1
                || sawInternalPeriod || abbreviations.contains(key))
        }
        var chunks: [String] = []
        var rest = Array(text.trimmingCharacters(in: .whitespacesAndNewlines))
        while rest.count > limit {
            let window = Array(rest.prefix(limit))
            var cut: Int? = nil // exclusive end of the head chunk
            var i = window.count - 1
            while i >= 0 {
                let c = window[i]
                if ".!?;\n".contains(c) {
                    let next: Character? = i + 1 < rest.count ? rest[i + 1] : nil
                    let followedBySpaceOrEnd = next == nil || next == " "
                        || next == "\n" || next == "\t"
                    if c == "\n" || followedBySpaceOrEnd {
                        if c == "." && isAbbreviation(window, i) {
                            i -= 1
                            continue
                        }
                        cut = i + 1
                        break
                    }
                }
                i -= 1
            }
            if let found = cut, found < limit / 3 { cut = nil }
            if cut == nil {
                // Last space, but not the space right after an
                // abbreviation, so "Dr. Smith" stays together.
                var j = window.count - 1
                while j >= 0 {
                    if window[j] == " " || window[j] == "\n" {
                        if j > 0 && window[j - 1] == "."
                            && isAbbreviation(window, j - 1) {
                            j -= 1
                            continue
                        }
                        cut = j
                        break
                    }
                    j -= 1
                }
            }
            guard let cut, cut > 0 else { break }
            let head = String(rest[..<cut])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !head.isEmpty { chunks.append(head) }
            rest = Array(rest[cut...])
            while let first = rest.first,
                  first == " " || first == "\n" || first == "\t" {
                rest.removeFirst()
            }
        }
        let tail = String(rest).trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { chunks.append(tail) }
        return chunks
    }

    func stopSpeaking() {
        activeUtteranceIDs = []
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

            var lastLevelDispatch = Date.distantPast
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                req.append(buffer)
                let rms = SpeechManager.rms(buffer)
                let now = Date()
                // JV_V220 throttle main-thread updates to ~4/s.
                guard now.timeIntervalSince(lastLevelDispatch) >= 0.25 else { return }
                lastLevelDispatch = now
                Task { @MainActor in
                    guard let self, self.isListening else { return }
                    self.level = min(1, CGFloat(rms) * 18)
                    // JV_V220 speech-level RMS resets the 5s
                    // silence timer even before words arrive.
                    if rms >= SpeechManager.speechRMSThreshold {
                        self.noteSpeech()
                    }
                }
            }
            engine.prepare()
            try engine.start()
            isListening = true
            status = "Listening... speak now. Mic stops after 5 seconds of silence; keep talking and it stays open. Say only ignore to stop."
            startSilenceWatch()

            task = recognizer.recognitionTask(with: req) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        let heard = result.bestTranscription.formattedString
                        // JV_V221: only the exact standalone
                        // command "ignore" (punctuation allowed)
                        // stops the mic, and only once the
                        // transcript is final/stable. A partial
                        // "ignore" may be the start of a longer
                        // sentence ("ignore me and tell me..."),
                        // so it must never stop listening early;
                        // the longer final transcript is kept
                        // and can be sent as normal. The
                        // silence timer below applies the same
                        // rule to a stable exact "ignore".
                        let command = heard.lowercased()
                            .trimmingCharacters(in: .whitespacesAndNewlines
                                .union(.punctuationCharacters))
                        if result.isFinal && command == "ignore" {
                            self.transcript = ""
                            self.stop()
                            self.status = "Ignored. Mic is off."
                            return
                        }
                        if heard != self.transcript && !heard.isEmpty {
                            self.noteSpeech() // JV_MIC_5S_V207 speech resets silence timer
                        }
                        self.transcript = heard
                        if result.isFinal { self.stop() }
                    }
                    if error != nil {
                        // JV_V221 recognition ended (stable):
                        // an exact standalone "ignore" is the
                        // stop command, never a message to send.
                        let ended = self.transcript.lowercased()
                            .trimmingCharacters(
                                in: .whitespacesAndNewlines
                                    .union(.punctuationCharacters))
                        if ended == "ignore" {
                            self.transcript = ""
                            self.status = "Ignored. Mic is off."
                        }
                        self.stop()
                    }
                }
            }
        } catch {
            status = "Mic could not start: \(error.localizedDescription)"
            stop()
        }
    }

    /// Speech heard (transcript change or speech-level RMS):
    /// push the 5-second silence deadline out again.
    /// Throttled so RMS callbacks cannot churn the timer.
    private func noteSpeech() {
        guard isListening else { return }
        let now = Date()
        guard now.timeIntervalSince(lastSilenceReset) >= 0.8 else { return }
        startSilenceWatch()
    }

    private func startSilenceWatch() {
        lastSilenceReset = Date()
        silenceTimer?.invalidate()
        // 5 seconds of silence (not a hard 5-second recording cap):
        // noteSpeech() reschedules this whenever speech is recognised.
        silenceTimer = Timer.scheduledTimer(withTimeInterval: SpeechManager.micSilenceSeconds, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isListening else { return }
                // JV_V221 stable transcript: 5s of silence
                // after only "ignore" means the standalone
                // command, so stop and clear it instead of
                // leaving it ready to send. A longer stable
                // transcript ("ignore me...") is kept.
                let stable = self.transcript.lowercased()
                    .trimmingCharacters(in: .whitespacesAndNewlines
                        .union(.punctuationCharacters))
                if stable == "ignore" {
                    self.transcript = ""
                    self.stop()
                    self.status = "Ignored. Mic is off."
                    return
                }
                self.stop()
                self.status = self.transcript.isEmpty
                    ? "5 seconds of silence and I heard nothing, so the mic is off. Tap it when you are ready."
                    : "Got it. Tap Ask Jarvis, or tap the mic to add more."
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
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in
            // JV_V220 chunked speech: speaking ends only when
            // the last queued utterance finishes.
            self.activeUtteranceIDs.remove(id)
            if self.activeUtteranceIDs.isEmpty { self.isSpeaking = false }
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in
            self.activeUtteranceIDs.remove(id)
            if self.activeUtteranceIDs.isEmpty { self.isSpeaking = false }
        }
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
                OrbView(thinking: store.thinking, waking: speech.isListening, size: 170, status: store.orbStatusText)
                    .padding(.top, 18)
                Text(store.thinking ? "Thinking..." : (speech.isSpeaking ? "Jarvis is speaking" : "Live"))
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.white)
                VoiceWave(level: speech.level, active: speech.isListening || speech.isSpeaking)
                Text("Tap orb to change style")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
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
                Text("Brain: \(store.effectiveBrain.label). Voice: \(store.effectiveVoiceName). Change them in Chat or Settings.")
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
            speech.speak(reply, rate: Float(store.voiceRate), voiceName: store.effectiveVoiceName)
        }
    }
}
