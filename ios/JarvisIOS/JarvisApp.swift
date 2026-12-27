import SwiftUI

// Jarvis native iPhone app v186 (3.3.17). Real SwiftUI, no web view.
// FREE public edition: restrictions stay. Same app as VIP, only VIP differs.
@main
struct JarvisApp: App {
    @StateObject private var store = JarvisStore()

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

    var body: some View {
        ZStack {
            if store.isSignedIn {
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
    }
}

struct IntroView: View {
    var body: some View {
        VStack(spacing: 16) {
            OrbView(thinking: false, size: 150)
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

// Gmail-name boom: one name field, no password, asked once.
struct LoginView: View {
    @EnvironmentObject var store: JarvisStore
    @State private var name = ""
    @State private var busy = false
    @State private var error = ""

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            OrbView(thinking: busy, size: 150)
            Text("JARVIS")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("Type your Gmail name and boom, you are in.\nNo password. Jarvis asks once and remembers.")
                .font(.subheadline)
                .foregroundColor(JarvisTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            TextField("Your Gmail name", text: $name)
                .textInputAutocapitalization(.words)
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
                    Text(busy ? "Waking Jarvis..." : "Enter Jarvis")
                        .font(.headline)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(JarvisTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .disabled(busy || name.trimmingCharacters(in: .whitespaces).isEmpty)
            .padding(.horizontal, 24)
            if !error.isEmpty {
                Text(error)
                    .font(.subheadline).foregroundColor(.red.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            Spacer()
            Text("A PRODUCT OF TRY-OFF-NT")
                .font(.caption.weight(.bold))
                .foregroundColor(JarvisTheme.muted)
                .padding(.bottom, 18)
        }
        .background(JarvisTheme.navy.ignoresSafeArea())
    }

    private func signIn() {
        busy = true
        error = ""
        Task { @MainActor in
            do {
                try await store.signIn(name: name)
            } catch {
                self.error = "Could not sign in: \(error.localizedDescription)"
            }
            busy = false
        }
    }
}
