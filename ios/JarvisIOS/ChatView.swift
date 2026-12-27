import SwiftUI

// Bright blue orb, red while thinking, animated rings. Tap spins it 360.
struct OrbView: View {
    var thinking: Bool
    var size: CGFloat = 150
    @State private var spin: Double = 0

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let pulse = 1.0 + 0.03 * sin(t * 2.2)
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(
                            (thinking ? Color.red : JarvisTheme.accent)
                                .opacity(0.55 - Double(i) * 0.14),
                            style: StrokeStyle(lineWidth: 2, dash: [10, 7]))
                        .frame(width: size * (1.06 + CGFloat(i) * 0.16),
                               height: size * (1.06 + CGFloat(i) * 0.16))
                        .rotationEffect(.degrees(t * (i % 2 == 0 ? 22 : -16) + Double(i) * 40))
                }
                Circle()
                    .fill(RadialGradient(
                        colors: thinking
                            ? [Color(red: 1, green: 0.55, blue: 0.45), Color.red, Color(red: 0.45, green: 0.02, blue: 0.05)]
                            : [Color(red: 0.75, green: 0.95, blue: 1), Color(red: 0.15, green: 0.55, blue: 1), Color(red: 0.02, green: 0.15, blue: 0.55)],
                        center: .init(x: 0.38, y: 0.34), startRadius: 4, endRadius: size * 0.62))
                    .frame(width: size, height: size)
                    .shadow(color: (thinking ? Color.red : JarvisTheme.accent).opacity(0.8),
                            radius: 26, x: 0, y: 0)
                Circle()
                    .stroke(Color.white.opacity(0.35), lineWidth: 1.5)
                    .frame(width: size * 0.72, height: size * 0.72)
                    .rotationEffect(.degrees(spin))
                Circle()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: size * 0.10, height: size * 0.10)
                    .offset(x: -size * 0.20, y: -size * 0.24)
            }
            .scaleEffect(pulse)
            .frame(width: size * 1.45, height: size * 1.45)
        }
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.9)) { spin += 360 }
        }
        .accessibilityLabel(thinking ? "Jarvis is thinking" : "Jarvis orb")
    }
}

struct ChatView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var draft = ""
    @StateObject private var dictation = SpeechManager()
    @FocusState private var composerFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        OrbView(thinking: store.thinking, size: 118)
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
            composer
        }
        .background(JarvisTheme.navy.ignoresSafeArea())
        .onChange(of: dictation.transcript) { value in
            if dictation.isListening && !value.isEmpty { draft = value }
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
                        Label(brain.label, systemImage: store.brain == brain ? "checkmark.circle.fill" : "circle")
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "brain.head.profile")
                    Text(store.brain.label).font(.subheadline.weight(.semibold))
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
                    .frame(width: 42, height: 42)
                    .background(JarvisTheme.panel)
                    .clipShape(Circle())
            }
            .accessibilityLabel(dictation.isListening ? "Stop dictation" : "Dictate")
            TextField("Message Jarvis", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($composerFocused)
                .foregroundColor(.white)
                .padding(.horizontal, 14).padding(.vertical, 11)
                .background(JarvisTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            Button {
                sendDraft()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 38))
                    .foregroundColor(draft.trimmingCharacters(in: .whitespaces).isEmpty
                                     ? JarvisTheme.muted : JarvisTheme.accent)
            }
            .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || store.thinking)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(JarvisTheme.navy.opacity(0.97))
    }

    private func sendDraft() {
        let text = draft
        draft = ""
        dictation.stop()
        Task { @MainActor in
            let reply = await store.send(text)
            if store.speakReplies && !reply.isEmpty {
                SpeechManager.shared.speak(reply, rate: Float(store.voiceRate))
            }
        }
    }
}
