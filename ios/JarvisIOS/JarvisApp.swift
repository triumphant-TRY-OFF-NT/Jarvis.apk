import SwiftUI
import UserNotifications

// Jarvis native iPhone app v285 (3.3.17, build285). Real SwiftUI, no web view.
// Same app both editions; the VIP target compiles JV_VIP_UNLIMITED (private only). Normal restrictions stay.
// JV_MORNING_BRIEF_V204: local notification tap opens the in-app
// Morning Brief call screen. Apple limits (honest): no boot/power-on
// ring, no full-screen incoming call, no PSTN phone-network call.
final class JarvisNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let id = response.notification.request.identifier
        let route = response.notification.request.content.userInfo["jarvis_route"] as? String
        if id == "jarvis-morning-brief" || route == "morning-brief" {
            NotificationCenter.default.post(name: Notification.Name("JarvisMorningBriefTap"), object: nil)
        }
        completionHandler()
    }
}

@main
struct JarvisApp: App {
    @StateObject private var store = JarvisStore()
    private let notificationDelegate = JarvisNotificationDelegate()
    init() { UNUserNotificationCenter.current().delegate = notificationDelegate }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var showIntro = true
    @State private var showMorningBrief = false

    var body: some View {
        ZStack {
            if store.canEnterApp { // JV_V220 signed-in or offline guest
                TabView {
                    ChatView()
                        .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right.fill") }
                    LiveView()
                        .tabItem { Label("Live", systemImage: "waveform") }
                    ToolsView()
                        .tabItem { Label("Tools", systemImage: "wrench.and.screwdriver.fill") }
                    SettingsView()
                        .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                }
                .tint(JarvisTheme.accent)
            } else {
                LoginView()
            }
            if showIntro {
                IntroView()
                    .transition(.opacity)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            withAnimation(.easeOut(duration: 0.5)) { showIntro = false }
                        }
                    }
            }
        }
        .background(JarvisTheme.navy.ignoresSafeArea())
        .onAppear { Task { await store.resumeTrustedDevice(); await store.prepareMorningBriefOnOpen(); await store.refreshVipStatus() } } // JV_VIP_REDEEM_V202 JV_V208 expiry-safe Morning Brief reschedule on open
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("JarvisMorningBriefTap"))) { _ in
            showMorningBrief = true // JV_MORNING_BRIEF_V204 tap -> in-app call screen
        }
        .sheet(isPresented: $showMorningBrief) {
            MorningBriefCallView().environmentObject(store)
        }
    }
}

struct IntroView: View {
    var body: some View {
        VStack(spacing: 16) {
            OrbView(thinking: false, waking: true, size: 150)
            Text("JARVIS")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("A PRODUCT OF TRY-OFF-NT")
                .font(.caption.weight(.bold))
                .foregroundColor(JarvisTheme.bright)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JarvisTheme.navy.ignoresSafeArea())
    }
}

// JV_V284 login order (labels build285): number + password first
// is Continue with Google AND number + password where Google
// exists; this iPhone build has no Google sign-in yet, so it
// honestly shows number + password. SMS code ONLY under
// Trouble signing in? / Forgot password, never routine.
// Register-first, 409 account_exists falls back to login.
struct LoginView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var phone = ""
    @State private var password = ""
    @State private var nicknameDraft = "" // JV_V220 optional nickname
    @State private var showReset = false
    @State private var resetCode = ""
    @State private var resetNewPassword = ""
    @State private var busy = false
    @State private var error = ""
    @State private var note = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Spacer(minLength: 24)
                OrbView(thinking: false, waking: busy, size: 150, status: store.orbStatusText)
                Text("JARVIS")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text("Enter your phone number and password.\nNew here? The password you enter becomes your password. This iPhone then stays signed in — no password every time.")
                    .font(.subheadline)
                    .foregroundColor(JarvisTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                TextField("Phone number, e.g. 0803 123 4567", text: $phone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .autocorrectionDisabled()
                    .foregroundColor(.white)
                    .padding(15)
                    .background(JarvisTheme.panel)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 24)
                SecureField("Password (at least 8 characters)", text: $password)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .foregroundColor(.white)
                    .padding(15)
                    .background(JarvisTheme.panel)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 24)
                // JV_V220 nickname optional here, saved on
                // sign-in/guest entry; Settings can edit it.
                TextField("Nickname (optional) - what Jarvis should call you",
                          text: $nicknameDraft)
                    .autocorrectionDisabled()
                    .foregroundColor(.white)
                    .padding(15)
                    .background(JarvisTheme.panel)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 24)
                Button {
                    signIn()
                } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(.white) }
                        Text(busy ? "Waking Jarvis..." : "Continue")
                            .font(.headline)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(JarvisTheme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .disabled(busy
                          || phone.trimmingCharacters(in: .whitespaces).isEmpty
                          || password.isEmpty)
                .padding(.horizontal, 24)
                // JV_V217 forgot password entry (phone forgot).
                Button {
                    forgotPassword()
                } label: {
                    Text("Trouble signing in? / Forgot password")
                        .font(.headline)
                        .foregroundColor(JarvisTheme.bright)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .overlay(RoundedRectangle(cornerRadius: 16)
                            .stroke(JarvisTheme.bright.opacity(0.6), lineWidth: 1))
                }
                .disabled(busy)
                .padding(.horizontal, 24)
                // JV_V220 offline guest: no account, no data.
                Button {
                    // JV_V236 reserved creator nickname:
                    // rejected, not saved, stay on login.
                    if !store.enterGuest(
                        nickname: nicknameDraft) {
                        error = JarvisStore
                            .reservedNicknameMessage
                        note = ""
                    }
                } label: {
                    Text("Continue offline as guest")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(JarvisTheme.panelLight)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .disabled(busy)
                .padding(.horizontal, 24)
                if showReset {
                    // Only shown when the server said SMS is
                    // configured and a reset can be done. With
                    // no SMS this step never appears and the
                    // honest no-code message shows instead.
                    TextField("SMS reset code", text: $resetCode)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .autocorrectionDisabled()
                        .foregroundColor(.white)
                        .padding(15)
                        .background(JarvisTheme.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 24)
                    SecureField("New password (8 to 128 characters)", text: $resetNewPassword)
                        .textContentType(.newPassword)
                        .autocorrectionDisabled()
                        .foregroundColor(.white)
                        .padding(15)
                        .background(JarvisTheme.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 24)
                    Button {
                        resetPassword()
                    } label: {
                        HStack(spacing: 8) {
                            if busy { ProgressView().tint(.white) }
                            Text(busy ? "Resetting password..." : "Reset password")
                                .font(.headline)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(JarvisTheme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .disabled(busy
                              || resetCode.trimmingCharacters(in: .whitespaces).isEmpty
                              || resetNewPassword.isEmpty)
                    .padding(.horizontal, 24)
                    Button {
                        showReset = false
                        resetCode = ""
                        resetNewPassword = ""
                        error = ""
                        note = "Enter your number and password, then Continue."
                    } label: {
                        Text("Back to sign in")
                            .font(.headline)
                            .foregroundColor(JarvisTheme.bright)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .overlay(RoundedRectangle(cornerRadius: 16)
                                .stroke(JarvisTheme.bright.opacity(0.6), lineWidth: 1))
                    }
                    .disabled(busy)
                    .padding(.horizontal, 24)
                }
                if !note.isEmpty {
                    Text(note)
                        .font(.subheadline).foregroundColor(JarvisTheme.bright)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                if !error.isEmpty {
                    Text(error)
                        .font(.subheadline).foregroundColor(.red.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                Text("No SMS code for normal sign-in — an SMS code is only for trouble signing in / forgot password, and only if SMS is set up (NigeriaSMS free 100; if the free SMS codes have finished, Jarvis will say so). Nickname is optional. Guest mode works offline for local tools; chat and VIP need sign-in. Continue with Google is on the web/Android first screen; Google sign-in is not available in this iPhone build yet, so use number + password here.")
                    .font(.caption)
                    .foregroundColor(JarvisTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Spacer(minLength: 24)
                Text("A PRODUCT OF TRY-OFF-NT")
                    .font(.caption.weight(.bold))
                    .foregroundColor(JarvisTheme.muted)
                    .padding(.bottom, 18)
            }
        }
        .background(JarvisTheme.navy.ignoresSafeArea())
        .onAppear {
            if phone.isEmpty { phone = store.phone }
            if nicknameDraft.isEmpty { nicknameDraft = store.nickname }
        }
    }

    private func signIn() {
        busy = true
        error = ""
        note = ""
        Task { @MainActor in
            do {
                // JV_V235 nickname goes in the register
                // payload. A new account with a reserved
                // nickname is rejected: the server words
                // show below and the nickname is NOT saved
                // on this iPhone. Existing + correct
                // password + reserved nickname still signs
                // in (backend ignores the typed nickname).
                _ = try await store.phoneSignIn(
                    phone: phone, password: password, code: "",
                    nickname: nicknameDraft)
            } catch {
                self.error = error.localizedDescription
            }
            busy = false
        }
    }

    // JV_V217 phone forgot: POST /auth/phone/forgot via the
    // store. SMS configured + can_reset shows the code + new
    // password step; no SMS shows the honest server message
    // and no reset step (no code is coming). Network failure
    // says no reset code was requested - never a fake sent.
    private func forgotPassword() {
        if phone.filter({ $0.isNumber }).count < 7 {
            error = "Enter your phone number first, then tap Forgot password."
            note = ""
            return
        }
        busy = true
        error = ""
        note = "Checking password reset..."
        Task { @MainActor in
            do {
                let outcome = try await store.phoneForgot(phone: phone)
                showReset = outcome.canReset
                if !outcome.canReset {
                    resetCode = ""
                    resetNewPassword = ""
                }
                note = outcome.message
            } catch is URLError {
                showReset = false
                note = ""
                self.error = "Could not reach Jarvis, so no reset code was requested. Check your data and try again."
            } catch {
                showReset = false
                note = ""
                self.error = error.localizedDescription
            }
            busy = false
        }
    }

    // JV_V217 reset: code + new password, verify purpose
    // reset. Success signs this iPhone in (trusted device)
    // and the root view swaps to the app. Any failure keeps
    // this screen with the honest server/network words.
    private func resetPassword() {
        busy = true
        error = ""
        note = "Resetting password..."
        Task { @MainActor in
            do {
                try await store.phoneResetPassword(
                    phone: phone, code: resetCode,
                    newPassword: resetNewPassword)
                password = ""
                resetCode = ""
                resetNewPassword = ""
                showReset = false
                note = ""
            } catch is URLError {
                note = ""
                self.error = "Could not reach Jarvis, so the password was not reset. Check your data and try again."
            } catch {
                note = ""
                self.error = error.localizedDescription
            }
            busy = false
        }
    }
}
