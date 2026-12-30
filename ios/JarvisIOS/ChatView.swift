import SwiftUI

// build268: bright blue orb, purple waking/listening, red thinking.
// Tap cycles orb style + spins 360; style persists via @AppStorage.
struct OrbView: View {
    var thinking: Bool
    var waking: Bool = false
    var size: CGFloat = 150
    // JV_V221: nil hides the status; callers pass
    // store.orbStatusText so ONLINE shows only signed-in,
    // offline guest shows GUEST, signed-out OFFLINE.
    var status: String? = nil
    @State private var spin: Double = 0
    @AppStorage("jv_orb_style") private var orbStyle = "wireframe"
    private var orbColor: Color {
        if thinking { return .red }
        if waking { return .purple }
        if orbStyle == "gold" { return Color(red: 0.95, green: 0.75, blue: 0.25) } // JV_V220
        if orbStyle == "galaxy" { return Color(red: 0.62, green: 0.35, blue: 1.0) } // JV_V220
        return JarvisTheme.accent
    }
    private var gradientColors: [Color] {
        if thinking {
            return [Color(red: 1, green: 0.55, blue: 0.45), Color.red, Color(red: 0.45, green: 0.02, blue: 0.05)]
        }
        if waking {
            return [Color(red: 0.9, green: 0.75, blue: 1), Color.purple, Color(red: 0.25, green: 0.05, blue: 0.55)]
        }
        if orbStyle == "gold" {
            return [Color(red: 1, green: 0.92, blue: 0.55), Color(red: 0.95, green: 0.72, blue: 0.18), Color(red: 0.45, green: 0.28, blue: 0.02)]
        }
        if orbStyle == "galaxy" {
            return [Color(red: 0.85, green: 0.75, blue: 1), Color(red: 0.35, green: 0.20, blue: 0.85), Color(red: 0.05, green: 0.02, blue: 0.25)]
        }
        return [Color(red: 0.75, green: 0.95, blue: 1), Color(red: 0.15, green: 0.55, blue: 1), Color(red: 0.02, green: 0.15, blue: 0.55)]
    }
    private var ringCount: Int { orbStyle == "minimal" ? 0 : (orbStyle == "ring" ? 1 : 3) }

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let pulse = 1.0 + 0.03 * sin(t * 2.2)
            ZStack {
                ForEach(0..<ringCount, id: \.self) { i in
                    Circle()
                        .stroke(
                            orbColor.opacity(orbStyle == "glow" ? 0.75 - Double(i) * 0.14 : 0.55 - Double(i) * 0.14),
                            style: StrokeStyle(lineWidth: 2, dash: [10, 7]))
                        .frame(width: size * (1.06 + CGFloat(i) * 0.16),
                               height: size * (1.06 + CGFloat(i) * 0.16))
                        .rotationEffect(.degrees(t * (i % 2 == 0 ? 22 : -16) + Double(i) * 40))
                }
                Circle()
                    .fill(RadialGradient(
                        colors: gradientColors,
                        center: .init(x: 0.38, y: 0.34), startRadius: 4, endRadius: size * 0.62))
                    .frame(width: size, height: size)
                    .shadow(color: orbColor.opacity(orbStyle == "glow" ? 0.95 : 0.8),
                            radius: 26, x: 0, y: 0)
                Circle()
                    .stroke(Color.white.opacity(0.35), lineWidth: 1.5)
                    .frame(width: size * 0.72, height: size * 0.72)
                    .rotationEffect(.degrees(spin))
                Circle()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: size * 0.10, height: size * 0.10)
                    .offset(x: -size * 0.20, y: -size * 0.24)
                if orbStyle == "galaxy" && !thinking { // JV_V220 galaxy stars
                    ForEach(0..<14, id: \.self) { i in
                        Circle().fill(Color.white.opacity(0.85))
                            .frame(width: 2.5, height: 2.5)
                            .offset(x: size * CGFloat(sin(Double(i) * 2.39)) * 0.34,
                                    y: size * CGFloat(cos(Double(i) * 1.71)) * 0.34)
                    }
                }
                if size >= 80, let status { // JV_V221 status on the orb, ONLINE only signed-in
                    HStack(spacing: 5) {
                        Circle().fill(status == "ONLINE" ? Color.green : Color.orange).frame(width: 7, height: 7)
                        Text(status)
                            .font(.system(size: max(9, size * 0.085), weight: .bold))
                            .tracking(2)
                            .foregroundColor(.white)
                    }
                    .offset(y: size * 0.63)
                }
            }
            .scaleEffect(pulse)
            .frame(width: size * 1.45, height: size * 1.45)
        }
        .onTapGesture {
            let styles = ["wireframe", "glow", "ring", "minimal", "gold", "galaxy"] // JV_V220
            orbStyle = styles[((styles.firstIndex(of: orbStyle) ?? 0) + 1) % styles.count]
            withAnimation(.easeInOut(duration: 0.9)) { spin += 360 }
        }
        .accessibilityLabel(thinking ? "Jarvis is thinking" : (waking ? "Jarvis waking, tap to change orb" : "Jarvis orb, tap to change orb"))
    }
}

struct ChatView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var draft = ""
    @StateObject private var dictation = SpeechManager()
    @FocusState private var composerFocused: Bool
    @State private var showTools = false // JV_V220 Tools/+ near composer
    @State private var showLive = false // JV_V220 LIVE near composer

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        OrbView(thinking: store.thinking, waking: dictation.isListening, size: 118, status: store.orbStatusText)
                            .padding(.top, 6)
                        Text(store.thinking ? "Jarvis is thinking..." : "Jarvis")
                            .font(.headline)
                            .foregroundColor(.white)
                        ForEach(store.messages) { msg in
                            bubble(msg)
                                .id(msg.id)
                        }
                        if store.thinking {
                            HStack(spacing: 6) {
                                ProgressView().tint(JarvisTheme.bright)
                                Text("Thinking").font(.caption).foregroundColor(JarvisTheme.muted)
                                Spacer()
                            }
                            .id("thinking")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                }
                .onChange(of: store.messages.count) { _ in
                    if let last = store.messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
            quickRow
            composer
        }
        .background(JarvisTheme.navy.ignoresSafeArea())
        .sheet(isPresented: $showTools) {
            ToolsView().environmentObject(store)
        }
        .sheet(isPresented: $showLive) {
            LiveView().environmentObject(store)
        }
        .onChange(of: dictation.transcript) { value in
            if dictation.isListening && !value.isEmpty {
                draft = value
            } else if value.isEmpty {
                // JV_V221 final/stable "ignore" cleared the
                // transcript: do not leave the partial
                // "ignore" sitting in the composer to send.
                // A longer draft ("ignore me...") is kept.
                let cmd = draft.lowercased()
                    .trimmingCharacters(in: .whitespacesAndNewlines
                        .union(.punctuationCharacters))
                if cmd == "ignore" { draft = "" }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("JARVIS").font(.headline).foregroundColor(.white)
                Text(store.nickname.isEmpty ? "At your service" : "At your service, \(store.nickname)")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
            }
            Spacer()
            Menu {
                ForEach(Brain.allCases) { brain in
                    Button {
                        store.setBrain(brain)
                    } label: {
                        Label(brain.label + ((brain == .openai || brain == .groq) && !store.serverVIP ? " (VIP)" : ""),
                              systemImage: store.effectiveBrain == brain ? "checkmark.circle.fill" : "circle")
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "brain.head.profile")
                    Text(store.effectiveBrain.label).font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(JarvisTheme.panelLight)
                .clipShape(Capsule())
            }
            Button {
                store.clearChat()
            } label: {
                Image(systemName: "trash")
                    .foregroundColor(JarvisTheme.muted)
                    .padding(9)
                    .background(JarvisTheme.panel)
                    .clipShape(Circle())
            }
            .accessibilityLabel("Clear chat")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func bubble(_ msg: ChatMessage) -> some View {
        let mine = msg.role == "user"
        return HStack {
            if mine { Spacer(minLength: 44) }
            Text(msg.text)
                .font(.body)
                .foregroundColor(.white)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(mine ? JarvisTheme.panelLight : JarvisTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(JarvisTheme.accent.opacity(mine ? 0.0 : 0.35), lineWidth: 1))
                .textSelection(.enabled)
            if !mine { Spacer(minLength: 44) }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Button {
                if dictation.isListening {
                    dictation.stop()
                } else {
                    dictation.start()
                }
            } label: {
                Image(systemName: dictation.isListening ? "mic.fill" : "mic")
                    .font(.title3)
                    .foregroundColor(dictation.isListening ? .red : JarvisTheme.bright)
                    .frame(width: 44, height: 44) // JV_V220 >=44pt target
                    .background(JarvisTheme.panel)
                    .clipShape(Circle())
            }
            .accessibilityLabel(dictation.isListening ? "Stop dictation" : "Dictate")
            TextField("Message Jarvis", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($composerFocused)
                .foregroundColor(.white)
                .padding(.horizontal, 14).padding(.vertical, 11)
                .frame(minHeight: 44)
                .background(JarvisTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            Button {
                sendDraft()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 38))
                    .foregroundColor(draft.trimmingCharacters(in: .whitespaces).isEmpty
                                     ? JarvisTheme.muted : JarvisTheme.accent)
                    .frame(width: 44, height: 44) // JV_V220 >=44pt target
            }
            .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || store.thinking)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(JarvisTheme.navy.opacity(0.97))
    }

    // JV_V220 one slim scrollable row near the composer:
    // Tools/+ and LIVE access plus Deep/Web, every target
    // >=44pt, nothing stuffy stacked above the composer.
    // Deep think / web search: server-VIP only (backend enforces).
    private var quickRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                quickButton("Tools", icon: "plus") { showTools = true }
                quickButton("LIVE", icon: "waveform") { showLive = true }
                chip("Deep think", on: store.effectiveDeepThink) {
                    store.setDeepThink(!store.deepThink)
                }
                chip("Web search", on: store.effectiveWebSearch) {
                    store.setWebSearch(!store.webSearch)
                }
                if !store.serverVIP {
                    Text("VIP").font(.caption.weight(.bold))
                        .foregroundColor(.yellow)
                        .frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.top, 4)
    }
    private func quickButton(_ title: String, icon: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.bold))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(JarvisTheme.panelLight)
                .clipShape(Capsule())
        }
    }
    private func chip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.caption.weight(.semibold))
                .foregroundColor(on ? .white : JarvisTheme.muted)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(on ? JarvisTheme.accent : JarvisTheme.panel)
                .clipShape(Capsule())
        }
    }

    private func sendDraft() {
        let text = draft
        draft = ""
        dictation.stop()
        Task { @MainActor in
            let reply = await store.send(text)
            if store.speakReplies && !reply.isEmpty {
                SpeechManager.shared.speak(reply, rate: Float(store.voiceRate), voiceName: store.effectiveVoiceName)
            }
        }
    }
}
