import SwiftUI

// Muse-style Settings: grouped cards, search on top.
struct SettingsView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var search = ""
    @State private var nameDraft = ""
    @State private var sharingCredit = false

    private func matches(_ words: String) -> Bool {
        search.isEmpty || words.lowercased().contains(search.lowercased())
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    searchBar
                    if matches("profile nickname name account") { profileCard }
                    if matches("plan usage free vip enhance create video time limit reset") { usageCard }
                    if matches("brain gemini chatgpt groq auto model") { brainCard }
                    if matches("voice speak reply speed british") { voiceCard }
                    if matches("chat clear history") { chatCard }
                    if matches("creator about credit try-off-nt website phone email github motto") { creditCard }
                    if matches("apple limits iphone siri background notification sideload") { appleCard }
                    if matches("version build about jarvis") { versionCard }
                }
                .padding(16)
            }
            .background(JarvisTheme.navy.ignoresSafeArea())
            .navigationTitle("Settings")
        }
        .navigationViewStyle(.stack)
        .onAppear { nameDraft = store.nickname; store.resetUsageIfNewDay() }
        .sheet(isPresented: $sharingCredit) {
            ShareSheet(items: [creditText])
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundColor(JarvisTheme.muted)
            TextField("Search settings", text: $search)
                .foregroundColor(.white)
                .autocorrectionDisabled()
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(JarvisTheme.muted)
                }
            }
        }
        .padding(12)
        .background(JarvisTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .foregroundColor(JarvisTheme.muted)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(JarvisTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var profileCard: some View {
        card("Profile") {
            HStack(spacing: 12) {
                OrbView(thinking: false, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.nickname.isEmpty ? "Friend" : store.nickname)
                        .font(.headline).foregroundColor(.white)
                    Text(store.isVIP ? "VIP Unlimited" : "FREE plan")
                        .font(.caption).foregroundColor(JarvisTheme.bright)
                }
                Spacer()
            }
            HStack(spacing: 10) {
                TextField("Nickname", text: $nameDraft)
                    .foregroundColor(.white)
                    .padding(11)
                    .background(JarvisTheme.navy)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                Button("Save") {
                    let clean = nameDraft.trimmingCharacters(in: .whitespaces)
                    if !clean.isEmpty { store.setNickname(clean) }
                }
                .foregroundColor(.white)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(JarvisTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            Text("Jarvis asks your name once and remembers it on this iPhone.")
                .font(.caption).foregroundColor(JarvisTheme.muted)
        }
    }

    private var usageCard: some View {
        card("Your plan") {
            if store.isVIP {
                Label("VIP Unlimited", systemImage: "crown.fill")
                    .font(.headline).foregroundColor(.yellow)
                Text("No daily limits on time, enhance, create or video. No upsell.")
                    .font(.subheadline).foregroundColor(.white)
            } else {
                Text("FREE plan. Bars reset every day at midnight.")
                    .font(.subheadline).foregroundColor(.white)
                usageBar("Time today", used: store.minutesUsed, limit: store.minutesLimit, unit: "min")
                usageBar("Enhance", used: store.enhanceUsed, limit: store.enhanceLimit, unit: "")
                usageBar("Create / edit", used: store.createUsed, limit: store.createLimit, unit: "")
                usageBar("Video", used: store.videoUsed, limit: store.videoLimit, unit: "")
            }
            Button("Reset today's bars") { store.resetUsageNow() }
                .font(.subheadline).foregroundColor(JarvisTheme.bright)
        }
    }

    private func usageBar(_ title: String, used: Int, limit: Int, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(.subheadline).foregroundColor(.white)
                Spacer()
                Text(unit.isEmpty ? "\(used) / \(limit)" : "\(used) / \(limit) \(unit)")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(JarvisTheme.navy)
                    Capsule().fill(used >= limit ? Color.red : JarvisTheme.accent)
                        .frame(width: geo.size.width * CGFloat(min(1, Double(used) / Double(max(limit, 1)))))
                }
            }
            .frame(height: 8)
        }
    }

    private var brainCard: some View {
        card("Brain") {
            ForEach(Brain.allCases) { brain in
                Button { store.setBrain(brain) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(brain.label).foregroundColor(.white)
                            Text(brain.detail).font(.caption).foregroundColor(JarvisTheme.muted)
                        }
                        Spacer()
                        if store.brain == brain {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(JarvisTheme.bright)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            Text("Other brains stay hidden as backups on the server. If one is busy, Jarvis falls back by itself.")
                .font(.caption).foregroundColor(JarvisTheme.muted)
        }
    }

    private var voiceCard: some View {
        card("Voice") {
            Toggle("Jarvis speaks replies", isOn: Binding(
                get: { store.speakReplies },
                set: { store.setSpeakReplies($0) }))
                .foregroundColor(.white)
            VStack(alignment: .leading, spacing: 4) {
                Text("Voice speed").font(.subheadline).foregroundColor(.white)
                Slider(value: Binding(get: { store.voiceRate },
                                      set: { store.setVoiceRate($0) }), in: 0.35...0.65)
                    .tint(JarvisTheme.accent)
            }
            Button("Hear Jarvis voice") {
                SpeechManager.shared.speak(
                    "Good day, \(store.nickname.isEmpty ? "sir" : store.nickname). Jarvis at your service.",
                    rate: Float(store.voiceRate))
            }
            .foregroundColor(JarvisTheme.bright)
        }
    }

    private var chatCard: some View {
        card("Chat") {
            Button(role: .destructive) { store.clearChat() } label: {
                Label("Clear chat on this iPhone", systemImage: "trash")
            }
        }
    }

    private var creditText: String {
        """
        Jarvis - A PRODUCT OF TRY-OFF-NT
        Designed and created by ~TRY-ÕFF-NT~
        Creator: O.triumphant.k
        Location: Nigeria
        Phone: +2349126634922
        Email: triumphantottah@gmail.com
        Website: https://try-off-nt-creations.onrender.com
        GitHub: triumphant-TRY-OFF-NT
        Motto: ALWAYS TRY
        """
    }

    private var creditCard: some View {
        card("About the creator") {
            creditRow("Creator", "O.triumphant.k")
            creditRow("Designed and created by", "~TRY-ÕFF-NT~")
            creditRow("Location", "Nigeria")
            creditRow("Phone", "+2349126634922")
            creditRow("Email", "triumphantottah@gmail.com")
            creditRow("GitHub", "triumphant-TRY-OFF-NT")
            creditRow("Motto", "ALWAYS TRY")
            if let url = URL(string: "https://try-off-nt-creations.onrender.com") {
                Link(destination: url) {
                    Label("try-off-nt-creations.onrender.com", systemImage: "globe")
                        .foregroundColor(JarvisTheme.bright)
                }
            }
            Text("https://try-off-nt-creations.onrender.com")
                .font(.caption).foregroundColor(JarvisTheme.muted)
                .textSelection(.enabled)
            Button { sharingCredit = true } label: {
                Label("Share creator card", systemImage: "square.and.arrow.up")
                    .foregroundColor(JarvisTheme.bright)
            }
        }
    }

    private func creditRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label).font(.subheadline).foregroundColor(JarvisTheme.muted)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold)).foregroundColor(.white)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }

    private var appleCard: some View {
        card("iPhone limits, plain truth") {
            Text("Apple does not let any app like this replace Siri, read messages from other apps, float over other apps, listen in the background for a wake word, or send push notifications in this free-signed build. Jarvis works fully inside its own app: chat, Live voice, tools and local reminders.")
                .font(.subheadline).foregroundColor(.white)
            Text("This app is signed with your own free Apple ID (SideStore or AltStore). Refresh it before 7 days pass or it stops opening until you refresh. Your data stays.")
                .font(.subheadline).foregroundColor(.white)
        }
    }

    private var versionCard: some View {
        card("Jarvis") {
            creditRow("Version", "3.3.17")
            creditRow("Build", "186 (native iPhone app)")
            creditRow("Edition", store.isVIP ? "VIP Unlimited" : "FREE")
            Text("A PRODUCT OF TRY-OFF-NT")
                .font(.caption.weight(.bold)).foregroundColor(JarvisTheme.bright)
        }
    }
}
