import SwiftUI

// Muse-style Settings: grouped cards, search on top.
struct SettingsView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var search = ""
    @State private var nameDraft = ""
    @State private var sharingCredit = false
    @State private var vipCode = ""
    @State private var vipBusy = false
    @State private var vipNote = ""
    @State private var accountNote = ""
    @State private var accountBusy = false
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var changeBusy = false
    @State private var changeNote = ""
    @State private var changeNoteIsError = false
    @State private var confirmLogout = false
    @State private var recoveryEmailDraft = "" // JV_V235 backup email
    // JV_V239 draft syncs when the store value changes
    // (account switch / resume fetch) only while the
    // user is not editing and has no unsaved draft.
    @State private var recoveryEmailSynced = ""
    @FocusState private var recoveryEmailFocused: Bool
    @State private var recoveryBusy = false
    @State private var recoveryNote = ""
    @State private var recoveryNoteIsError = false
    @State private var confirmDelete = false

    private func matches(_ words: String) -> Bool {
        search.isEmpty || words.lowercased().contains(search.lowercased())
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    searchBar
                    if matches("profile nickname name account phone password change forgot reset logout delete sign out backup recovery email") { profileCard }
                    if matches("plan usage free vip code redeem enhance create video time limit reset") { usageCard }
                    if matches("brain gemini chatgpt groq auto model") { brainCard }
                    if matches("voice speak reply speed british butler premium aria jenny sonia") { voiceCard }
                    if matches("chat clear history") { chatCard }
                    if matches("whatsapp bot connect meta busy group message send email many people") { whatsappCard } // JV_WA_BOT_V204 JV_MAIL_V204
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
        .onAppear {
            nameDraft = store.nickname
            // JV_V240 onAppear never resets a dirty
            // recovery draft (or one being edited):
            // only a clean, unfocused draft follows
            // the store; synced always tracks store.
            if !recoveryEmailFocused
                && recoveryEmailDraft == recoveryEmailSynced {
                recoveryEmailDraft = store.recoveryEmail
            }
            recoveryEmailSynced = store.recoveryEmail
            store.resetUsageIfNewDay()
            Task { await store.refreshVipStatus() }
        }
        .onChange(of: store.recoveryEmail) { value in
            // JV_V239 store changed under Settings: follow
            // it only when not editing / not dirty, so a
            // typed-but-unsaved draft is never clobbered
            // and a stale account email never lingers.
            if !recoveryEmailFocused
                && recoveryEmailDraft == recoveryEmailSynced {
                recoveryEmailDraft = value
                recoveryEmailSynced = value
            }
        }
        .sheet(isPresented: $sharingCredit) {
            ShareSheet(items: [creditText])
        }
        .confirmationDialog("Log out of Jarvis on this iPhone?",
                            isPresented: $confirmLogout,
                            titleVisibility: .visible) {
            Button("Log out", role: .destructive) { logout() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This iPhone will ask for your phone number and password next time.")
        }
        .confirmationDialog("Delete your Jarvis account for good?",
                            isPresented: $confirmDelete,
                            titleVisibility: .visible) {
            Button("Delete account", role: .destructive) { deleteAccount() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your account and its data are deleted on the server, and this iPhone forgets your sign-in. This cannot be undone.")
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
                    Text(store.isVIP ? "VIP Unlimited" : "Normal plan")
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
                Button("Save") { saveNickname() }
                .foregroundColor(.white)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(JarvisTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            if !store.phone.isEmpty && !store.token.isEmpty {
                Text("Signed in with \(store.phone). This iPhone is a trusted device: reopening needs no password until you log out.")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
            }
            if store.isGuest && store.token.isEmpty {
                Text("Guest offline mode: no account on this iPhone. Local tools work; chat, VIP and server features need phone + password sign-in. The nickname above is saved only on this iPhone - edit it here any time.")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
            }
            Text(store.needsNickname
                 ? "Nickname is optional: pick what Jarvis should call you, or leave it and add it later. Google sign-in is not available in this iPhone build yet, so use number + password here."
                 : "Nickname is optional. Google sign-in is not available in this iPhone build yet, so use number + password here; Google is never needed to enter.")
                .font(.caption).foregroundColor(JarvisTheme.muted)
            if !accountNote.isEmpty {
                Text(accountNote).font(.caption).foregroundColor(JarvisTheme.bright)
            }
            // JV_V217 change password: current + new, this
            // trusted iPhone stays signed in, other devices
            // are signed out by the server.
            Divider().background(JarvisTheme.muted.opacity(0.4))
            Text("Change password")
                .font(.headline).foregroundColor(.white)
            Text("Enter your current Jarvis password and a new one (8 to 128 characters). This trusted device stays signed in; other devices are signed out and need the new password.")
                .font(.caption).foregroundColor(JarvisTheme.muted)
            SecureField("Current password", text: $currentPassword)
                .textContentType(.password)
                .autocorrectionDisabled()
                .foregroundColor(.white)
                .padding(11)
                .background(JarvisTheme.navy)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            SecureField("New password", text: $newPassword)
                .textContentType(.newPassword)
                .autocorrectionDisabled()
                .foregroundColor(.white)
                .padding(11)
                .background(JarvisTheme.navy)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            Button(changeBusy ? "Changing password..." : "Change password") { changePassword() }
                .foregroundColor(.white)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(JarvisTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(changeBusy || accountBusy
                          || currentPassword.isEmpty || newPassword.isEmpty)
            if !changeNote.isEmpty {
                Text(changeNote).font(.caption)
                    .foregroundColor(changeNoteIsError ? Color.red.opacity(0.9) : JarvisTheme.bright)
            }
            // JV_V235 Settings > Account backup email:
            // saved on the account only. Email sending is
            // not set up yet, so no code can be emailed
            // today (honest save-only copy, no fake sent).
            Divider().background(JarvisTheme.muted.opacity(0.4))
            Text("Account")
                .font(.headline).foregroundColor(.white)
            Text("Backup email")
                .font(.headline).foregroundColor(.white)
            Text("Optional recovery email for trouble signing in. It is saved on your account only; email sending is not set up yet, so Jarvis cannot email you a code today. Use number + password, or the SMS trouble code if SMS is set up. Google sign-in is not available in this iPhone build yet, so use number + password here.")
                .font(.caption).foregroundColor(JarvisTheme.muted)
            TextField("Backup email, e.g. you@example.com",
                      text: $recoveryEmailDraft)
                .focused($recoveryEmailFocused) // JV_V239
                .disabled(recoveryBusy) // JV_V240
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .foregroundColor(.white)
                .padding(11)
                .background(JarvisTheme.navy)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            Button(recoveryBusy ? "Saving backup email..." : "Save backup email") { saveRecoveryEmail() }
                .foregroundColor(.white)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(JarvisTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(recoveryBusy || accountBusy
                          || recoveryEmailDraft.trimmingCharacters(in: .whitespaces).isEmpty)
            if !recoveryNote.isEmpty {
                Text(recoveryNote).font(.caption)
                    .foregroundColor(recoveryNoteIsError ? Color.red.opacity(0.9) : JarvisTheme.bright)
            }
            Button(role: .destructive) { confirmLogout = true } label: {
                Label(store.isGuest && store.token.isEmpty
                      ? "Leave guest mode / sign in" : "Log out",
                      systemImage: "rectangle.portrait.and.arrow.right")
            }
            .disabled(accountBusy || changeBusy
                      || recoveryBusy) // JV_V241
            if !store.token.isEmpty {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Delete account", systemImage: "person.crop.circle.badge.xmark")
                }
                .disabled(accountBusy || changeBusy
                      || recoveryBusy) // JV_V241
            }
        }
    }

    private var usageCard: some View {
        card("Your plan") {
            if store.isVIP {
                Label("VIP Unlimited", systemImage: "crown.fill")
                    .font(.headline).foregroundColor(.yellow)
                Text("No daily limits on time, enhance, create or video. No upsell.")
                    .font(.subheadline).foregroundColor(.white)
                Text(store.vipStatusText)
                    .font(.caption).foregroundColor(JarvisTheme.muted)
            } else {
                // JV_V208: no usage bars here. The old Time/Video/
                // Create bars never moved for Normal (nothing on
                // iPhone increments them), so showing them was
                // fake. Daily limits are enforced by the server.
                Text("Normal plan with daily limits (checked by the Jarvis server).")
                    .font(.subheadline).foregroundColor(.white)
                Text("VIP only: Suit, Coding, Editing, Enhance, Busy, Jarvis Call, Morning Brief, Email many people (50), WhatsApp Bot, premium voices, smart games, ChatGPT/Groq, deep think, web search. Butler voice, basic chat and email to 1 person: included in Normal and VIP.")
                    .font(.caption).foregroundColor(JarvisTheme.muted)
            }
            if true { // redeem shown in both editions: server VIP is account-based
                // JV_VIP_REDEEM_V202 one-account code unlocks/extends VIP.
                HStack(spacing: 10) {
                    TextField("VIP code (VIP-XXXX-XXXX-XXXX)", text: $vipCode)
                        .foregroundColor(.white)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                        .padding(11)
                        .background(JarvisTheme.navy)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    Button(vipBusy ? "..." : "Redeem") { redeemVip() }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16).padding(.vertical, 11)
                        .background(JarvisTheme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .disabled(vipBusy || vipCode.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if !vipNote.isEmpty {
                    Text(vipNote).font(.caption).foregroundColor(JarvisTheme.bright)
                }
            }
            // No reset button: Normal cannot reset own limits.
        }
    }

    private var brainCard: some View {
        card("Brain") {
            ForEach(Brain.allCases) { brain in
                Button { store.setBrain(brain) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(brain.label + ((brain == .openai || brain == .groq) && !store.serverVIP ? " (VIP)" : "")).foregroundColor(.white)
                            Text(brain.detail).font(.caption).foregroundColor(JarvisTheme.muted)
                        }
                        Spacer()
                        if store.effectiveBrain == brain {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(JarvisTheme.bright)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            Text("ChatGPT and Groq are VIP (server checks your account). Normal uses Gemini / Jarvis Auto. Other brains stay hidden as backups on the server.")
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
            Text("Butler (British) is included in Normal and VIP. Premium named voices are VIP; if a named voice is not installed on this iPhone, Jarvis uses the closest voice.")
                .font(.caption).foregroundColor(JarvisTheme.muted)
            ForEach(["Butler", "Aria", "Jenny", "Sonia", "Libby", "Michelle", "Ava", "Emma", "Guy", "Ryan", "Christopher", "Eric"], id: \.self) { name in
                Button { store.setVoiceName(name) } label: {
                    HStack {
                        Text(name + (name == "Butler" ? " (Normal)" : (store.isVIP ? "" : " (VIP)")))
                            .foregroundColor(.white)
                        Spacer()
                        if store.effectiveVoiceName == name {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(JarvisTheme.bright)
                        }
                    }
                }
            }
            Button("Hear Jarvis voice") {
                SpeechManager.shared.speak(
                    "Good day, \(store.nickname.isEmpty ? "sir" : store.nickname). Jarvis at your service.",
                    rate: Float(store.voiceRate), voiceName: store.effectiveVoiceName)
            }
            .foregroundColor(JarvisTheme.bright)
        }
    }


    // JV_WA_BOT_V204 WhatsApp Bot: VIP only. JV_V208 Email:
    // 1 person Normal, many people (up to 50) VIP.
    private var whatsappCard: some View {
        card("WhatsApp Bot + Email") {
            Label("WhatsApp Bot: OFF - not connected", systemImage: "xmark.circle.fill")
                .foregroundColor(.red)
            Text(store.isVIP
                 ? "Bot is not live until official Meta WhatsApp Cloud API setup is finished. No pairing code. Groups: tagged only. Busy Mode is joined to the bot."
                 : "WhatsApp Bot and Email many people are VIP only. Email to 1 person, Butler voice and basic chat stay in Normal.")
                .font(.caption).foregroundColor(JarvisTheme.muted)
            NavigationLink("WhatsApp Bot connection") { WhatsAppBotView() }
                .foregroundColor(JarvisTheme.bright)
            NavigationLink(store.isVIP ? "Email many people (VIP, up to 50)" : "Email 1 person (Normal)") { EmailManyView() }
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
            Text("Apple does not let any app like this replace Siri, read messages from other apps, float over other apps, listen in the background for a wake word, or send push notifications in this free-signed build. Jarvis works fully inside its own app: chat, Live voice, tools and local reminders. Morning Brief on iPhone is a local notification at your chosen morning time; tap it to open the in-app Morning Brief call screen. Apple does not let Jarvis ring full-screen on boot/power-on or make a real phone-network (PSTN) call.")
                .font(.subheadline).foregroundColor(.white)
            Text("This app is signed with your own free Apple ID (SideStore or AltStore). Refresh it before 7 days pass or it stops opening until you refresh. Your data stays.")
                .font(.subheadline).foregroundColor(.white)
        }
    }

    private var versionCard: some View {
        card("Jarvis") {
            creditRow("Version", "3.3.17")
            creditRow("Build", "\(Edition.build) (native iPhone app)")
            Text("WhatsApp bot + Busy: Busy state syncs to the Jarvis backend for the bot. Bot is OFF (fail-closed) until Meta setup is done. Selected people only; important messages still come through.") // JV_BUSY_BOT_V192
            Text("Orb colours: bright blue normal, purple waking/listening, red thinking. Tap the orb to change its style; Jarvis remembers your choice.")
            creditRow("Edition", Edition.name + (store.serverVIP ? " + server VIP" : ""))
            Text("A PRODUCT OF TRY-OFF-NT")
                .font(.caption.weight(.bold)).foregroundColor(JarvisTheme.bright)
        }
    }

    private func saveNickname() {
        accountBusy = true
        accountNote = ""
        Task { @MainActor in
            do {
                try await store.saveNickname(nameDraft)
                accountNote = "Nickname saved."
            } catch {
                accountNote = error.localizedDescription
            }
            accountBusy = false
        }
    }

    // JV_V217: success only on the server answer; wrong
    // current password / weak new password / network failure
    // shows honest words and the password is not changed.
    // The trusted-device token is never cleared here.
    private func changePassword() {
        changeBusy = true
        changeNote = ""
        changeNoteIsError = false
        Task { @MainActor in
            do {
                changeNote = try await store.changePassword(
                    currentPassword: currentPassword,
                    newPassword: newPassword)
                currentPassword = ""
                newPassword = ""
            } catch is URLError {
                changeNote = "Could not reach Jarvis, so the password was not changed. Check your data and try again."
                changeNoteIsError = true
            } catch {
                changeNote = error.localizedDescription
                changeNoteIsError = true
            }
            changeBusy = false
        }
    }

    private func saveRecoveryEmail() {
        if recoveryBusy { return } // JV_V240
        // JV_V240 capture the submitted draft; the
        // field is disabled while saving and the
        // completion never clobbers a newer edit.
        let submitted240 = recoveryEmailDraft
        let session241 = store.token // JV_V241
        recoveryBusy = true
        recoveryNote = ""
        recoveryNoteIsError = false
        Task { @MainActor in
            do {
                recoveryNote = try await store.saveRecoveryEmail(submitted240)
                // JV_V241 save completion session check.
                if store.token != session241 {
                    recoveryNote = "Your sign-in changed while saving, so the backup email was not kept here."
                    recoveryNoteIsError = true
                    recoveryBusy = false
                    return
                }
                recoveryEmailSynced = store.recoveryEmail // JV_V239
                if recoveryEmailDraft == submitted240 {
                    recoveryEmailDraft = store.recoveryEmail
                } else {
                    recoveryNote += " Your newer edit is still in the box - tap Save backup email to save that one."
                }
            } catch is URLError {
                recoveryNote = "Could not reach Jarvis, so the backup email was not saved. Check your data and try again."
                recoveryNoteIsError = true
            } catch {
                recoveryNote = error.localizedDescription
                recoveryNoteIsError = true
            }
            recoveryBusy = false
        }
    }

    private func logout() {
        if recoveryBusy { return } // JV_V241
        accountBusy = true
        Task { @MainActor in
            await store.logout()
            accountBusy = false
        }
    }

    private func deleteAccount() {
        if recoveryBusy { return } // JV_V241
        accountBusy = true
        accountNote = ""
        Task { @MainActor in
            do {
                try await store.deleteAccount()
            } catch {
                accountNote = error.localizedDescription
            }
            accountBusy = false
        }
    }

    private func redeemVip() {
        vipBusy = true
        vipNote = ""
        Task { @MainActor in
            do {
                vipNote = try await store.redeemVip(code: vipCode)
                vipCode = ""
            } catch {
                vipNote = error.localizedDescription
            }
            vipBusy = false
        }
    }
}
