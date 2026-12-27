import Foundation
import SwiftUI

// Jarvis native iOS v186 (3.3.17). Real SwiftUI app: no web view anywhere.
// Chat talks to the same Jarvis backend Android uses.

enum Edition {
    static let isVIP = false
    static let name = "free"
}

enum Brain: String, CaseIterable, Identifiable {
    case gemini, openai, groq, auto
    var id: String { rawValue }
    var label: String {
        switch self {
        case .gemini: return "Gemini"
        case .openai: return "ChatGPT"
        case .groq: return "Groq"
        case .auto: return "Jarvis Auto"
        }
    }
    var detail: String {
        switch self {
        case .gemini: return "Google Gemini brain"
        case .openai: return "ChatGPT brain"
        case .groq: return "Fast Groq brain"
        case .auto: return "Jarvis picks the best brain"
        }
    }
}

struct ChatMessage: Identifiable, Codable, Equatable {
    var id: String
    var role: String // "user" or "jarvis"
    var text: String
    var date: Date
}

@MainActor
final class JarvisStore: ObservableObject {
    @Published var nickname: String
    @Published var token: String
    @Published var brain: Brain
    @Published var messages: [ChatMessage]
    @Published var thinking = false
    @Published var speakReplies: Bool
    @Published var voiceRate: Double
    @Published var enhanceUsed: Int
    @Published var createUsed: Int
    @Published var videoUsed: Int
    @Published var minutesUsed: Int
    @Published var usageDay: String

    private let defaults = UserDefaults.standard
    private let backend = "https://jarvis-brain-wn4n.onrender.com"

    var isSignedIn: Bool { !nickname.isEmpty && !token.isEmpty }
    var isVIP: Bool { Edition.isVIP }

    // FREE daily limits (same as Android FREE); VIP is unlimited.
    let enhanceLimit = 3
    let createLimit = 3
    let videoLimit = 1
    let minutesLimit = 60

    nonisolated init() {
        nickname = defaults.string(forKey: "jv_nickname") ?? ""
        token = defaults.string(forKey: "jv_token") ?? ""
        brain = Brain(rawValue: defaults.string(forKey: "jv_brain") ?? "auto") ?? .auto
        speakReplies = defaults.object(forKey: "jv_speak") as? Bool ?? true
        voiceRate = defaults.object(forKey: "jv_voice_rate") as? Double ?? 0.5
        enhanceUsed = defaults.integer(forKey: "jv_use_enhance")
        createUsed = defaults.integer(forKey: "jv_use_create")
        videoUsed = defaults.integer(forKey: "jv_use_video")
        minutesUsed = defaults.integer(forKey: "jv_use_minutes")
        usageDay = defaults.string(forKey: "jv_use_day") ?? ""
        if let data = defaults.data(forKey: "jv_messages"),
           let saved = try? JSONDecoder().decode([ChatMessage].self, from: data) {
            messages = saved
        } else {
            messages = []
        }
        // Inline new-day reset (init is nonisolated for @StateObject).
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        let today = f.string(from: Date())
        if usageDay != today {
            usageDay = today
            enhanceUsed = 0; createUsed = 0; videoUsed = 0; minutesUsed = 0
        }
    }

    private func todayKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    func resetUsageIfNewDay() {
        let today = todayKey()
        if usageDay != today {
            usageDay = today
            enhanceUsed = 0; createUsed = 0; videoUsed = 0; minutesUsed = 0
            saveUsage()
        }
    }

    func resetUsageNow() {
        usageDay = todayKey()
        enhanceUsed = 0; createUsed = 0; videoUsed = 0; minutesUsed = 0
        saveUsage()
    }

    private func saveUsage() {
        defaults.set(enhanceUsed, forKey: "jv_use_enhance")
        defaults.set(createUsed, forKey: "jv_use_create")
        defaults.set(videoUsed, forKey: "jv_use_video")
        defaults.set(minutesUsed, forKey: "jv_use_minutes")
        defaults.set(usageDay, forKey: "jv_use_day")
    }

    /// Returns false when a FREE limit is hit (caller shows the message).
    func countEnhance() -> Bool {
        resetUsageIfNewDay()
        if !isVIP && enhanceUsed >= enhanceLimit { return false }
        enhanceUsed += 1; saveUsage(); return true
    }
    func countCreate() -> Bool {
        resetUsageIfNewDay()
        if !isVIP && createUsed >= createLimit { return false }
        createUsed += 1; saveUsage(); return true
    }

    func setBrain(_ b: Brain) {
        brain = b
        defaults.set(b.rawValue, forKey: "jv_brain")
    }
    func setSpeakReplies(_ v: Bool) {
        speakReplies = v
        defaults.set(v, forKey: "jv_speak")
    }
    func setVoiceRate(_ v: Double) {
        voiceRate = v
        defaults.set(v, forKey: "jv_voice_rate")
    }
    func setNickname(_ name: String) {
        nickname = name
        defaults.set(name, forKey: "jv_nickname")
    }

    private func saveMessages() {
        if let data = try? JSONEncoder().encode(Array(messages.suffix(200))) {
            defaults.set(data, forKey: "jv_messages")
        }
    }

    func clearChat() {
        messages = []
        saveMessages()
    }

    // MARK: Backend

    private func post(path: String, body: [String: Any], auth: Bool) async throws -> [String: Any] {
        guard let url = URL(string: backend + path) else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Edition.name, forHTTPHeaderField: "X-Jarvis-Edition")
        if auth && !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        req.timeoutInterval = 90
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw NSError(domain: "Jarvis", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: "Server said \(http.statusCode). Try again."])
        }
        let obj = try JSONSerialization.jsonObject(with: data)
        return obj as? [String: Any] ?? [:]
    }

    /// Gmail-name boom: name field only, no password. Asked once, stored.
    func signIn(name: String) async throws {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let json = try await post(path: "/onboard", body: ["name": clean], auth: false)
        let newToken = (json["token"] as? String)
            ?? (json["access_token"] as? String)
            ?? (json["device_token"] as? String) ?? ""
        guard !newToken.isEmpty else {
            throw NSError(domain: "Jarvis", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Jarvis server did not send a sign-in token. Check data and try again."])
        }
        token = newToken
        defaults.set(newToken, forKey: "jv_token")
        setNickname(clean)
        if messages.isEmpty {
            messages = [ChatMessage(id: UUID().uuidString, role: "jarvis",
                                    text: "Hello \(clean). I am Jarvis, at your service. Ask me anything, or tap Live and talk to me.",
                                    date: Date())]
            saveMessages()
        }
    }

    func send(_ rawText: String) async -> String {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        messages.append(ChatMessage(id: UUID().uuidString, role: "user", text: text, date: Date()))
        saveMessages()
        thinking = true
        defer { thinking = false }
        do {
            if token.isEmpty { try await signIn(name: nickname.isEmpty ? "Friend" : nickname) }
            let json = try await post(path: "/chat", body: [
                "client_msg_id": UUID().uuidString,
                "message": text,
                "provider": brain.rawValue,
                "nickname": nickname
            ], auth: true)
            var reply = (json["reply"] as? String)
                ?? (json["text"] as? String)
                ?? (json["message"] as? String) ?? ""
            if reply.isEmpty { reply = "I heard you, but my brain sent an empty answer. Ask me again." }
            let clean = JarvisText.clean(reply)
            messages.append(ChatMessage(id: UUID().uuidString, role: "jarvis", text: clean, date: Date()))
            saveMessages()
            return clean
        } catch {
            let msg = "I could not reach my brain just now. Check your data, then ask again. (\(error.localizedDescription))"
            messages.append(ChatMessage(id: UUID().uuidString, role: "jarvis", text: msg, date: Date()))
            saveMessages()
            return msg
        }
    }
}

enum JarvisText {
    /// Clean writing: strip markdown marks so bubbles read like plain text.
    static func clean(_ s: String) -> String {
        var t = s
        // [label](url) -> label
        if let regex = try? NSRegularExpression(pattern: "\\[([^\\]]+)\\]\\([^)]+\\)") {
            t = regex.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "$1")
        }
        let lines = t.components(separatedBy: "\n").map { line -> String in
            var l = line
            while l.hasPrefix("#") { l.removeFirst() }
            if l.hasPrefix("> ") { l.removeFirst(2) }
            return l.trimmingCharacters(in: .whitespaces)
        }
        t = lines.joined(separator: "\n")
        for mark in ["**", "__", "```", "`"] {
            t = t.replacingOccurrences(of: mark, with: "")
        }
        while t.contains("\n\n\n") { t = t.replacingOccurrences(of: "\n\n\n", with: "\n\n") }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum JarvisTheme {
    static let navy = Color(red: 0.03, green: 0.07, blue: 0.16)
    static let panel = Color(red: 0.07, green: 0.13, blue: 0.26)
    static let panelLight = Color(red: 0.11, green: 0.20, blue: 0.38)
    static let accent = Color(red: 0.25, green: 0.65, blue: 1.0)
    static let bright = Color(red: 0.45, green: 0.85, blue: 1.0)
    static let muted = Color(red: 0.68, green: 0.78, blue: 0.92)
}
