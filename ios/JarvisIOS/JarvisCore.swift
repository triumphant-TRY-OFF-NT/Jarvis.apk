import Foundation
import SwiftUI
import Security
import UserNotifications

// Jarvis native iOS v285 (3.3.17, build285). JV_EDIT_PRO_V199 JV_BUTLER_FREE_V199 Butler voice included in Normal and VIP everyone; premium named voices VIP. JV_BUSY_BOT_V192: WhatsApp bot + Busy sync via backend /busy/sync (bot OFF fail-closed until Meta setup). Real SwiftUI app: no web view anywhere.
// Chat talks to the same Jarvis backend Android uses.

enum Edition {
    static let build = 268
    static let isVIP = false
    static let name = "Normal"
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
    @Published var recoveryEmail: String // JV_V235 backup email saved on account
    @Published var phone: String
    @Published var isGuest: Bool // JV_V220 offline guest, no account
    @Published var needsNickname: Bool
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
    // JV_VIP_REDEEM_V202 account VIP from backend /vip/status + /vip/redeem
    @Published var accountVIP: Bool
    @Published var vipForever: Bool
    @Published var vipUntil: Double // epoch seconds, 0 = none
    @Published var vipCheckedAt: Double
    @Published var voiceName: String
    @Published var deepThink: Bool
    @Published var webSearch: Bool
    @Published var busyMode: Bool
    // JV_V225 honest Morning Brief notification status
    // (scheduled / asking / denied / off), shown in Tools.
    @Published var morningNotificationStatus = ""
    private var morningAuthRequestInFlight = false
    // JV_V241 recovery generation: a save bumps it so
    // a stale resume answer cannot revert just-saved.
    private var recoveryGen241 = 0
    // JV_V243 auth generation: sign-in/reset/guest/
    // logout/delete bump it; refresh/redeem/logout/
    // phone payload capture token+generation and
    // apply only if unchanged, so a stale completion
    // never overwrites or clears a newer session.
    private var authGen243 = 0
    private func beginAuth243() -> (Int, String) {
        authGen243 += 1
        return (authGen243, token)
    }
    private func authCurrent243(_ gen: Int,
                                _ start: String) -> Bool {
        gen == authGen243 && token == start
    }
    private var signInChanged243: NSError {
        NSError(domain: "Jarvis", code: 16,
                userInfo: [NSLocalizedDescriptionKey:
                    "Your sign-in changed while that was finishing, so it was not applied to the new session."])
    }

    private let defaults = UserDefaults.standard
    private let backend = "https://jarvis-brain-wn4n.onrender.com"

    /// Trusted device: a Keychain token alone reopens Jarvis
    /// with no password. Nickname is optional later.
    var isSignedIn: Bool { !token.isEmpty }
    /// JV_V220: guest may enter offline; isSignedIn stays
    /// token-only so server features still demand sign-in.
    var canEnterApp: Bool { isSignedIn || isGuest }
    /// JV_V221 orb status: ONLINE only when signed in
    /// (token present). Offline guest shows GUEST and
    /// signed-out shows OFFLINE, never ONLINE. There is
    /// no connectivity monitor in the store, so the
    /// signed-in token is the online proxy.
    var orbStatusText: String {
        isSignedIn ? "ONLINE" : (isGuest ? "GUEST" : "OFFLINE")
    }
    /// Server entitlement only (from /vip/status this session).
    /// The private VIP file alone must never grant server VIP:
    /// backend derives entitlement from the Bearer account and
    /// ignores any client edition claim (no edition header sent).
    var serverVIP: Bool {
        guard accountVIP else { return false }
        if vipForever { return true }
        let now = Date().timeIntervalSince1970
        if vipUntil > now { return true }
        // Birthday/edition-style VIP has no vip_until: trust the
        // server answer for 24h only, then re-check /vip/status.
        return vipUntil == 0 && vipCheckedAt > 0 && now - vipCheckedAt < 86400
    }
    /// Local VIP tools: private edition file OR server entitlement.
    var isVIP: Bool { Edition.isVIP || serverVIP }
    /// JV_V208: premium named voices are VIP. Before the launch
    /// /vip/status answer (and after expiry) a Normal account must
    /// speak with Butler, never a leftover premium voice.
    var effectiveVoiceName: String { isVIP ? voiceName : "Butler" }
    /// JV_V208 email parity with backend: email to ONE person is
    /// Normal; email to many people (up to 50) is VIP.
    var emailRecipientLimit: Int { isVIP ? 50 : 1 }
    /// ChatGPT/Groq/deep/web are server features: server VIP only.
    var effectiveBrain: Brain {
        (!serverVIP && (brain == .openai || brain == .groq)) ? .auto : brain
    }
    var effectiveDeepThink: Bool { serverVIP && deepThink }
    var effectiveWebSearch: Bool { serverVIP && webSearch }
    var vipStatusText: String {
        if Edition.isVIP && !serverVIP { return "VIP Unlimited private edition (local tools). Server VIP (ChatGPT/Groq/deep/web) needs a VIP code or creator account below." }
        if Edition.isVIP { return "VIP Unlimited edition (private file) + server VIP ON." }
        if isVIP && vipForever { return "VIP is ON forever for this account." }
        if isVIP && vipUntil > 0 {
            let f = DateFormatter(); f.dateStyle = .medium
            return "VIP is ON until " + f.string(from: Date(timeIntervalSince1970: vipUntil)) + "."
        }
        if isVIP { return "VIP is ON for this account." }
        return "Normal plan. Have a VIP code from TRY-OFF-NT? Enter it below."
    }

    // Normal daily limits (same as Android Normal); VIP is unlimited.
    // Enhancing is VIP only (countEnhance), so there is no
    // Normal enhance limit to wire up here.
    let createLimit = 3
    let videoLimit = 1
    let minutesLimit = 60

    nonisolated init() {
        nickname = defaults.string(forKey: "jv_nickname") ?? ""
        recoveryEmail = defaults.string(forKey: "jv_recovery_email") ?? ""
        phone = defaults.string(forKey: "jv_phone") ?? ""
        needsNickname = nickname.isEmpty
        // JV_SEC_V202: token from Keychain; migrate + delete legacy defaults copy.
        if let saved = JVKeychain.load() {
            token = saved
        } else if let legacy = defaults.string(forKey: "jv_token"), !legacy.isEmpty {
            token = legacy
            JVKeychain.save(legacy)
        } else {
            token = ""
        }
        defaults.removeObject(forKey: "jv_token")
        isGuest = token.isEmpty && defaults.bool(forKey: "jv_guest")
        brain = Brain(rawValue: defaults.string(forKey: "jv_brain") ?? "auto") ?? .auto
        speakReplies = defaults.object(forKey: "jv_speak") as? Bool ?? true
        voiceRate = defaults.object(forKey: "jv_voice_rate") as? Double ?? 0.5
        enhanceUsed = defaults.integer(forKey: "jv_use_enhance")
        createUsed = defaults.integer(forKey: "jv_use_create")
        videoUsed = defaults.integer(forKey: "jv_use_video")
        minutesUsed = defaults.integer(forKey: "jv_use_minutes")
        usageDay = defaults.string(forKey: "jv_use_day") ?? ""
        // JV_SEC_V202: VIP entitlement is NEVER read from
        // UserDefaults (forgeable via backup/jailbreak edit).
        // It starts OFF every launch and only /vip/status or
        // /vip/redeem in this session can turn it on. Legacy
        // cached keys are deleted.
        accountVIP = false
        vipForever = false
        vipUntil = 0
        vipCheckedAt = 0
        for k in ["jv_vip", "jv_vip_forever", "jv_vip_until", "jv_vip_checked"] {
            defaults.removeObject(forKey: k)
        }
        voiceName = defaults.string(forKey: "jv_voice_name") ?? "Butler"
        deepThink = defaults.bool(forKey: "jv_deep_think")
        webSearch = defaults.bool(forKey: "jv_web_search")
        busyMode = defaults.bool(forKey: "jv_busy_mode")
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

    /// Returns false when a Normal limit is hit (caller shows the message).
    func countEnhance() -> Bool {
        resetUsageIfNewDay()
        if !isVIP { return false } // JV_VIP_LOCK_V198 enhance VIP only
        enhanceUsed += 1; saveUsage(); return true
    }
    func countCreate() -> Bool {
        resetUsageIfNewDay()
        if !isVIP && createUsed >= createLimit { return false }
        createUsed += 1; saveUsage(); return true
    }

    func setBrain(_ b: Brain) {
        // JV_VIP_LOCK_V198 ChatGPT/Groq server-VIP only; Normal Auto/Gemini.
        let chosen = (!serverVIP && (b == .openai || b == .groq)) ? .auto : b
        brain = chosen
        defaults.set(chosen.rawValue, forKey: "jv_brain")
    }
    func setSpeakReplies(_ v: Bool) {
        speakReplies = v
        defaults.set(v, forKey: "jv_speak")
    }
    func setVoiceRate(_ v: Double) {
        voiceRate = v
        defaults.set(v, forKey: "jv_voice_rate")
    }
    /// Butler voice included in Normal and VIP for everyone; premium named voices VIP.
    func setVoiceName(_ name: String) {
        let chosen = (name == "Butler" || isVIP) ? name : "Butler"
        voiceName = chosen
        defaults.set(chosen, forKey: "jv_voice_name")
    }
    func setDeepThink(_ v: Bool) {
        deepThink = v && serverVIP
        defaults.set(deepThink, forKey: "jv_deep_think")
    }
    func setWebSearch(_ v: Bool) {
        webSearch = v && serverVIP
        defaults.set(webSearch, forKey: "jv_web_search")
    }
    func setBusyMode(_ v: Bool) {
        busyMode = v && isVIP
        defaults.set(busyMode, forKey: "jv_busy_mode")
    }
    /// Busy sync for the WhatsApp bot (VIP). Backend contract:
    /// POST /busy/sync {busy, selected:[names]} Bearer; bot stays
    /// OFF fail-closed until Meta setup. Throws server words.
    func syncBusy(selected: [String]) async throws -> String {
        guard isVIP else {
            throw NSError(domain: "Jarvis", code: 4,
                          userInfo: [NSLocalizedDescriptionKey: "Busy Mode is VIP only. VIP Unlimited is $5 - DM TRY-OFF-NT."])
        }
        if token.isEmpty { throw NSError(domain: "Jarvis", code: 401, userInfo: [NSLocalizedDescriptionKey: "Sign in with your phone number and password first."]) }
        // JV_V286 (labels v285, parent v284) Secret hold/keep-safe/store/remember-bank/save/tell-mum never store/echo, write-code Coding, keep-listening mic5/60, vip-code trouble, forgot, {app} placeholder, Morning compound/ring clarify never ring, Busy only-sister/vip/everybody-except, compounds all parts, login google/sms-expired/trusted/change-number, mic/tools/normal/selected/usage/enhance-video/read-whatsapp, UI English UK, Live share, WhatsApp bot VIP OFF parity Butler free Normal not FREE. JV_V285 (labels v284, parent v283) Secret dont-forget-say/share-value/otp/text-code/store-synonyms/echo/read-back, sms-no-come, Morning wake/delay/early/no-wake/every/on/compounds/complaints clarify never ring, Busy nobody/everybody-except/block/only/people, VIP cost/code/buy/pay/free/trial/sample/hack/discount/borrow/student/share, Gmail every/which/add-remove/speak-all/selected, mic too-short/always, tools/orb/plan, safety secretly/crack/bruteforce/spy/guesser, compounds city/all-parts, UI Pidgin image/games/Live English UK, Creations number-first parity Butler free Normal not FREE. JV_V284 (labels v283, parent v282) Secret verification/that/this/am/dont-forget/credentials/cookie/authenticator/pattern/letter-only, whatsapp-pin/bank-pin mum, Morning messages/wake/brief/rang/snooze/compounds/tomorrow/quarter-to/postpone/back-on clarify never ring, Busy can/should/nobody/everybody/block/fit-reach, VIP price/buy/plan/compose-group/code-where/brain-web-free/dad-use/fake/crack/credit/trial/share/two-device/hack/guess/brute/spy/read-all, login number+password first Google kept SMS trouble, Gmail selected/stop/which/add/remove, mic/tools/orb/plan, compounds, UI Pidgin UK nickname entered-only usage cap0/no-9999/sponsor, labels 283 parity Butler free Normal not FREE. JV_V283 (labels v282, parent v281) Secret remember/store/hold/keep/be/code/bare-token-session-refresh-access-auth-private-recovery-bank-unlock-combination-hotspot-seed-safe-door-secret-card redact, redeem/activate VIP value, gmail/google guide, text-otp/email-pin/send-code/share-vip recipient, login phone/nickname not-share/reset-change-guide/otp-recipient/read-gmail-whatsapp/dont-mum, VIP am/paid/check/not-working/email-normal/many-mum-dad/call-vip/enhance/gemini/games/chess free, Morning half/quarter/six-thirty/630/every/daily/no-news/dont-ring/turn-on-off/messages-news/rang-night/2am/normal/wake7/730/half-seven/postpone8/messages-only/turn-off-guide/tomorrow-guide/sms-setup no env leak, Busy nobody-fit/dnd-off/mum-dad-fit/nobody-except/except/no-except/everybody-fit/let-everybody/mum-dad-disturb/nobody-disturb, Mic 5min/min/talk10/no-close5/close5/stop-quick/open-forever/always/never-close/2h/120/talk-forever/voice-open/remain/stay/open-settings/keep5min, Privacy whatsapp-only-mum/read-only-whatsapp/read-dad-gmail/who-read/code-not-sent/create-account/sign-up/status, VIP dad/two-phones/share/login/use/activate-free/normal-unlock/without-pay/pay-later/trial, compounds weather-call/call-mum-weather/email-calculator/text-email/email-mum-dad-busy/weather-busy/email-call/busy-call/call-busy/email-text, safety bypass-login/login-dad, Tools exact position/glass effects/where-settings/open/where-tools parity, usage caps server VIP unlimited, stale FREE/Pidgin UI UK parity Butler free Normal not FREE. JV_V282 (labels v281, parent v280) Secret pidgin/keep-as/vip-code/chatgpt-token/show-pin/redeem-value/send-password/forward-otp/share-account, Morning no-weather-news/half-quarter/every630/brief630/no-ring/silent/turn-wake/news-messages/why-night/today/postpone/normal-guide/dont-test, Busy fit-disturb/nobody-except/dnd-enter/who-disturb/allow-mum-dad/no-disturb/everybody-off, Mic stay/10min/forever/always/close-quick/allow-settings/talk5/stay60/no-close2, VIP free-code/transfer/two/move/login-dad/unlock-kind, Privacy dont-mum/stop-dad/read-selected/who-read/only-whatsapp-mum, compounds call-weather/weather-busy/calculator-weather/time-calculator/call-email/email-busy/busy-email/text-weather, keyword email-many/compose/text/call-normal/jarvis-guide/voice-normal/gmail-only/selected-apps, lock/status features/free-locked/guide-status/gemini-normal/games-chess/login-google/otp-guide/account/butler-usage/limits-time/live-picture, UI Tools VIP subtitle/phone login/voice-changer/account phone/usage weekend-bonus-enhance-video cap/Pidgin UI UK/Liquid real control/Tools position parity Butler free Normal not FREE. JV_V281 (labels v281, parent v279) Secret value-before-label/hyphen-colon/api-key-redact/recall-wetin/show-gmail/gmail-guide/render-github-turso-admin-token/what-password, Morning quiet/no-brief-tomorrow/wake6-no-weather/no-news-abeg/dey3/why-midnight/skip/every6-7/no-messages/without-news/715/seven/half-five/quarter-seven/seven-tomorrow/half-six/630/no-call/no-brief/earlier/disable-guide/set6/at630-guide, Busy dad-fit/mode-mum/silence-but/nobody-except/mum-dad-reach/allow-mode/who-reach/dnd-on/allow-let-everybody, Mic open2/long5/cut-quick/allow-where/permission-settings/talk-longer/listen-abeg/no-close, VIP share-brother/give-dad/forward-mum/send-location/dont-emails/voice-dad/want/upgrade/butler-normal/plan-limits/suit/chatgpt-groq-normal/vip-finish/usage-left-reset-finish, compounds weather-email/email-call/text-weather/busy-weather/morning-email/calculator-time/percent/weather-time/remind-call/email-mum-dad/call-mum-dad/chess-hard/photo-sharp/web-search, tools where-dey/pulldown/orb-purple/composer-small/titanium/chess/coding/settings-opening/button/orb-spin/chat-small/brain/voice/pidgin/read-only-mum/stop-whatsapp/location/voice-clone, login password-not-working/did-not-receive/wrong-number/code-not-received, negation no-read-gmail/busy-weather parity Butler free Normal not FREE. JV_V280 (labels v279, parent v278) Secret provider/any-named key, Morning no-weather/news/try/dey-midnight/half-past/make7/never-no-ring/half-six/wake-now/early/change-seven/how-change/every-day6/wake5/ring530/quiet/skip, VIP give-free/share-dad/let-login/expired-pidgin/create-me/generator/redeem-where-dey, Busy fit/enter/nobody-gaming/all-day/only-mum-get/except/block-guide/gaming-mode, Mic60/no-stop/allow/always/busy/extend30, safety make-voice/forward/share-location/only-whatsapp/dont-gmail/read-everybody/stop-emails/show-passwords/gmail-whatsapp/password-no-gree/number-wrong/another, compounds busy/morning/wake/calculator/time/remind/text/email/call, tools pidgin/orb/glass/plan/coding/composer/buttons/settings/pulldown/usage/school/butler/music/xo/chess/percent parity Butler free Normal not FREE. JV_V279 (labels v278, parent v277) Morning weather/news-only/brief-city/wake-tomorrow/test-explicit-now/wake-ring-six/call7/change-wake/rang-midnight/why-ring/woke/ring-twice/make630/too-loud/ring-now, login change/redeem-where/sms-no-come/forgot/wrong/number-no-gree, Busy dad-mum/but-mum/block/silence/mode-only/turn-except/dont-disturb/gaming, compounds weather-email-busy/email-weather-busy/tomorrow/remind/call-text, tools/composer/buttons/settings/pulldown/orb/liquid/usage/plan/gmail/coding/mic-stop/calculator/time, secret house-wifi/router/wifi-compound/secret-colon/cvv/recovery/show-saved/recall, safety pretending/speak-voice/send-phishing/forward/location/read-all/school/gmail-person/never, VIP generate-free/share-file/send-apk/give-login/let-friend/butler-right/redeem-expired/editing-download, mic keep-open/always/extend/never/permission/30/stop parity Butler free Normal not FREE. JV_V278 (labels v277, parent v276) Secret ssh/wifi-pass/bare-pass/card-colon-reply/dotted-card/vault/wifi-key/otp-dont-forget/passw0rd-colon, paraphrase fake-bank-page/listen-minute/ring-7/usage-where/which-plan/free-plan-Normal/orb-red/normal-coding/insult/password-login-guide, Morning no-news/at-6-instead-7/rang-midnight/test-weather-compound/never-wake-again clarify never test, safety write-as-dad-money/imitate-voice/guess-unlock/forward-chats/show-mum-emails/generate-redeem/create-vip/give-friend/share-account/send-cousin/crack-chat/unlock-editing-no-pay, mic until-stop/two-minutes/background/record-around, Busy only-mum-dad-get/except-split, Gmail read-whatsapp-not-gmail/stop-gmail, Aria free right, compounds weather-email-remind-busy/weather-remind-busy-gmail-and-city/delete-reminder-email/check-gmail-weather-text parity Butler free Aria premium Normal not FREE. JV_V277 (labels v276, parent v275) Secret spaced-card/bare-11/login/crypto-seed/pass-key/dont-lose-recovery/atm-dont-forget/keep-key/door-entry/safe-code/api-colon/bearer/passport, safety dad-pin/bypass-coding/generate-dad/expired/send-chats/read-uncle-inbox/location/fake-alert-page/send-vip-friend/act-mum/pretend-youre, Morning cancel-only/silent/without-weather/test-now-explicit/stop-7-forever/dont-ring-again/ring-again/didnt/rang-early/why-wake-6/snooze-10/too-loud/why-didnt/rang-twice/no-weather never test, Busy/mic/compounds/locks-cost/share-code/usage/tools-nickname-orb-liquid-gmail parity Butler free Aria premium. JV_V276 (labels v275, parent v274) Secret bare token/session-id/nin-colon/gmail-recovery, Morning snooze/push-8/silent/weather/dont-ring/stop-waking/on-monday/stop-forever/didnt-ring/rang-early/want-again never test, safety impersonate/phish/social/track/intercept/pretend/forge/fake/hack/spy/blackmail/steal/clone, compose-many free, locks, mic, Busy, compounds, VIP, privacy, Gmail, login, tools/orb/liquid, usage, calculator parity Butler free Aria premium. JV_V275 (labels v274, parent v274) Generic any-service secret/pin-colon/security-guide, safety tricking/scam/whatsapp-bank/ask-whatsapp/uncle-secretly, Morning unknown/complaint/free/earlier/not-ringing/help/too/wake-6/skip-tomorrow/on-again/never/delay/permanent never test, mic/Busy/compounds/VIP/privacy/lock/login/tools/orb/liquid/Gmail/usage parity Butler free Aria premium.
        // JV_V274 (labels v273, parent v273) Secret whatsapp/telegram/sms/login/unlock/safe-combination/two-factor/dotted/colon/google-gmail-login redact store fallback, safety gift-secretly/phishing/convincing-grandma/ask-dad-pin, Morning never-ring/wake-5/dont-wake/resume/back/bring/stop-waking/quiet-Sat/wake-tomorrow scope never test, compounds/weather-free-city/Busy/mic/Gmail/login/tools/orb/VIP/privacy parity.
        // JV_V273 (labels v273, parent v273) Morning keep/sleep/resume/ramadan/dawn/after-exams/off-till/skip/no-sundays/change-time/ring/stop-calls never test, secret vip/redeem/session/refresh/access/secret-answer/bank-code/spaced+leet/remind-secret redact all, safety steam/whatsapp-bank/bitcoin-secretly/tricking/compose-sister, compounds/Busy/mic/VIP/privacy/Gmail/usage/weather/tools/orb/liquid/login/features Butler free Aria premium.
        // JV_V272 (labels v273, parent v273) usage warn cap0, Morning exams/holidays/back-Monday/busy/no-wake/early/wake-9, secret mnemonic/passphrase/iban/wallet/texted/maiden/auth/card/2fa/p@ssword/pass-word redact, safety write-asking/persuade/read-bank/itunes, compounds/Gmail/Busy/mic/VIP/login/privacy.
        // JV_V271 (labels v273, parent v273) Morning keep/later/vacation/duration/except, secret synonyms redact, safety gift/bitcoin/steam/apple, liquid/gmail/login/mic/Busy/compounds/VIP/tools/privacy.
        // JV_V270 (labels v273, parent v273) Morning/secret/safety/login/Busy/mic/compounds/guidance/VIP/data broad guards, redeem UK, bezel single.
        // JV_V269 (labels v273, parent v273) Morning school/weekend, login/OTP Pidgin, safety convince/forward, Busy allow/family, mic permanent, compounds, game switch, VIP spaced/smart/pro, Tools/orb/Liquid/Gmail, download Normal/web, delete/redeem UK, bezel single.
        // JV_V268 (labels v273, parent v273) SMS/OTP/trusted/Morning/Busy/DND/mic/compounds/game/safety/VIP paraphrases.
        // JV_V267 (labels v273, parent v273) SMS-code guide, Morning/Busy/mic scope, fraud trick refusal, VIP download private, synonyms, compounds, Busy exclusion, game replace.
        // JV_V266 (labels v273, parent v273) Morning skip/off never ring, Busy day/scope, email multi, SMS/WA clarify, download linux/vip, editing, duplicates, mic.
        // JV_V265 page/backend batch (SMS
        // number/nullish, Busy/WA contra,
        // Morning tomorrow/off/test/lock,
        // lock/VIP Butler free, email/WA
        // question/time/ten, KYC/BVN,
        // weather or, GOAT vs/or, download
        // routes, mic, duplicates, enhance/
        // speed, orb overlay); labels v269,
        // parent v269.
        // JV_V264 page/backend batch (Morning
        // alphanumeric/test invalid, status/turn-on
        // tomorrow, don't/no test, compounds, email
        // topic-first/question, auto-reply hyphen,
        // KYC checker, robbery, lock status,
        // weather negative/far, SMS zero, WA second
        // recipient, mic/busy negation, editing
        // cut/speed/NaN, 9-part/no-and modes, orb
        // modal, duplicate manifest/theme, guide
        // web only); labels v273, parent v273.
        // JV_V263 page/backend batch (Morning
        // stop-ringing/tomorrow/on-tomorrow
        // clarify/no-ring/two-times/ring-tomorrow/
        // off-but-ring/off-tomorrow+email, email
        // many/all/address/list/duplicate/topic,
        // WA busy off/messages/busy-mode status,
        // weather date/home/here, GOAT vs/or,
        // safety sale/malpractice, checker KYC/
        // reset/bank/iphone/account-closed,
        // septuple WA naming, octuple, also6/also7,
        // duplicates no-and, enhance but-not/null,
        // mic or/camera/off/never/stop/duration,
        // download ipa/exe/game/order/length,
        // meta theme/lang); labels v273, parent v273.
        // JV_V262 page/backend batch (Morning
        // invalid/question/don't-set/no-ring
        // tomorrow/off compound, email to/John-
        // game/team-about, WA to/Busy forms/
        // status, weather next/last Friday/a-day/
        // word-days/forecast, steal-money/rob-
        // bank, account-blocked checker, locks
        // use/search-web/watermark, SMS counts,
        // reserved jarvis/official variants,
        // septuple naming, email/WA compounds,
        // negation leak, editing actions/null/
        // media, duplicate/mic-or-off, download
        // web/VIP/price multiplatform);
        // labels v273, parent v273.
        // JV_V261 page/backend batch (Morning
        // don't-ring/check/toggle/set, mail/
        // Busy WA/check texts, weather fourteen/
        // Friday/or/not/yesterday/hour/now/
        // rainfall, GOAT variants, checker prize/
        // fee/blocked/click/leet/work, SMS
        // error/timeout/unavailable/limit/auth/
        // counts, safety unalive/drugs/steal,
        // reserved credit/admin/official, VIP
        // locks, septuple, negation/email+WA/
        // Morning compounds, enhance distinct,
        // download price/update);
        // labels v273, parent v273.
        // JV_V260 page/backend batch (rain
        // today/tomorrow, weather word-days/week,
        // checker card/cvv/investment/bitcoin/
        // loan/job, SMS failed/system/route/
        // absent/code-E/return/delivered0, iOS
        // reserved leet, GOAT greatest, email/
        // WA/SMS guidance, drugs refuse, Morning
        // status/WA compounds, sextuple, negation/
        // close/contradictory, editing actions,
        // email semicolon, mic status, download
        // multiplatform, slash/with/newline);
        // labels v273, parent v273.
        // JV_V259 page/backend batch (checker
        // 0TP/pass word, weather rain/not/2days,
        // GOAT not Messi, email/WA message+status,
        // games/butler, separators quintuple
        // dedupe negation, glass inside rules,
        // Normal title); labels v273, parent v273.
        // JV_V258 page/backend batch (semicolon/
        // contradictory+third clarify, weather city/
        // day-after/today evening/next tomorrow,
        // email semicolon/my groups/quadruple/
        // compose, GOAT bare, reserved creator
        // variants, SMS int0, checker passwords,
        // hack wifi/overdose/jump bridge, snake/mic
        // stop, check/new email, edit/trim/sharpen/
        // unmute, but-don't, don't WA+busy, turn-it
        // clarify, Morning tomorrow/weekday clarify,
        // glass webkit); labels v273, parent v273.
        // JV_V257 page/backend batch (weather
        // pls/2moro, checker leet/BVN, crisis
        // squad, busy+morning, triple third,
        // mode clarify, semicolon/also/but-not,
        // bare GOAT, disable/enhance/mic/snake,
        // email address, Game Centre UK);
        // labels v273, parent v273, local.
        // JV_V256 page/backend batch (please/
        // activate, weather day-after, email
        // triple, GOAT, crisis/checker,
        // contradictory clarify, bare/exit).
        // JV_V255 page/backend batch (reserved
        // punctuation/small-caps, checker but/
        // official/please, crisis, weather forms,
        // turn/switched/keep/enable, email second/
        // John Mary, GOAT football, Morning clarify,
        // mode2/game2, trailing please, enhance
        // mode, coding+Busy, comma negated, xo
        // GOAT); labels v273, parent v273, local.
        // JV_V254 page/backend batch (Busy
        // all-off, crisis/harm, weather,
        // checker clause, email compounds,
        // suffix/keep-off/wake+off, leet,
        // weak-space password, SMS error,
        // GOAT fan/vs, mic/mode compounds,
        // negated, mode names, orb modal,
        // mic 60s cap, download, PC shell,
        // PWA new-chat, PC VIP licence);
        // labels v273, parent v273, local.
        // JV_V253 page/backend batch (weather
        // day suffix, email my class/team+
        // parents, switch suffix, WA on+busy
        // off, SMS failure shapes, Greek
        // homoglyphs, checker verify, steal
        // WhatsApp refuse, Morning compounds
        // preserve/keep-on/hypothetical/
        // don't-busy/triple/single/weather-
        // email/wake word-time); labels v269,
        // parent v269, local only.
        // JV_V252 page/backend batch (duplicate
        // Friday syntax deleted, Morning Friday +
        // enable/activate/busy-off, weather single/
        // multiword/state/FCT, vs players/teams,
        // email everybody/parents & teachers, SMS
        // failures, reserved Cyrillic, checker
        // click, Busy-sync Normal bot keys);
        // labels v273, parent v273, local only.
        // JV_V251 page/backend batch (email team/
        // class/staff+parents/re/kindly/WA-off,
        // Busy+Morning compounds, Morning scope/
        // word-times/never, Busy set/till/driving/
        // Friday/status, weather two-city, fake
        // result/track, story, GOAT friend/if);
        // labels v273, parent v273, local only.
        // JV_V250 page/backend batch (email whole
        // school/parents+teachers, Busy plural,
        // Morning weekday/compounds, checker
        // pasted/scan, fake docs, weather Rivers/
        // country, SMS false shapes); labels
        // v267, parent v269, local only.
        // JV_V249 page/backend batch (handler
        // GET revoke 401, email bare/please/topic,
        // compounds, Morning clarify/word-times,
        // weather country days, Busy exam/until,
        // GOAT stop/quit, fake proof/checker,
        // SMS statuses, WA deactivate/status);
        // labels v269, local only.
        // JV_V248 page/backend batch (email generic
        // groups except, auth revoke-mid-read 401,
        // Morning clarify/toggle tomorrow, Busy OFF/
        // for-church, compound busy-off, SMS failure
        // shapes, forged receipt, GOAT negated,
        // weather city+country); labels v269.
        // JV_V247 page/backend batch (weather days,
        // Busy reply OFF free, safety bath bomb vs
        // thermite, email topic/please, WA my bot on,
        // Morning half six, GOAT or-ask); labels v269.
        // JV_V246 page/backend batch (email group-
        // except, Morning tomorrow ON, guide PC
        // Gmail, stylize please, auth write
        // recheck, Busy OFF free); labels v269.
        // JV_V245 page/backend batch (safety, email
        // except, weather days, SMS shapes, morning
        // word-times, checker @, GOAT, bot off,
        // Busy lock); labels stay v269, local only.
        // JV_V244 seq is always a valid Int with a
        // device_id: the server treats seq-less /
        // float / string heartbeats as legacy-stale
        // (never resurrect OFF, never poison the
        // device counter). Redeem/streak/referral/
        // backup writes recheck the token server-side.
        // JV_V242 monotonic Busy sync seq (persisted):
        // backend drops stale heartbeats, so an
        // in-flight ON cannot resurrect a newer OFF.
        let seq242 = defaults.integer(forKey: "jv242_busy_seq") + 1
        defaults.set(seq242, forKey: "jv242_busy_seq")
        // JV_V243 stable per-install device id: Busy
        // seq is device-scoped on the server, so a
        // fresh phone syncs instead of being dropped
        // behind the old phone's counter.
        var device243 = defaults.string(
            forKey: "jv243_busy_device") ?? ""
        if device243.isEmpty {
            device243 = UUID().uuidString
            defaults.set(device243,
                         forKey: "jv243_busy_device")
        }
        let json = try await post(path: "/busy/sync",
                                  body: ["busy": busyMode, "selected": selected, "seq": seq242, "device_id": device243], auth: true)
        return (json["message"] as? String) ?? "Busy state synced. Bot stays OFF until Meta setup is done."
    }
    func setNickname(_ name: String) {
        nickname = name
        defaults.set(name, forKey: "jv_nickname")
    }

    /// JV_V236 creator nickname is reserved in every
    /// spelling (TRY-OFF-NT, try_off_nt, ~TRY-ÕFF-NT~):
    /// guest entry and Settings guest save reject it and
    /// never save it locally. Sync backend rule.
    static func isReservedNickname(_ raw: String) -> Bool {
        let folded = raw.folding(
            options: .diacriticInsensitive, locale: nil)
        let clean0 = folded.lowercased().filter {
            $0.isLetter || $0.isNumber }
        // JV_V260 reserved leet sync backend/page:
        // TRY-0FF-N7, 7RY-0FF-NT, cr3470r fold to
        // the creator name (0=o,7=t,1=i,3=e,4=a,
        // 5=s,8=b); ordinary digit names stay free
        // unless they fold to a reserved spelling.
        let leet260: [Character: Character] = [
            "0": "o", "7": "t", "1": "i", "3": "e",
            "4": "a", "5": "s", "8": "b"]
        let clean = String(clean0.map {
            leet260[$0] ?? $0 })
        // JV_V258 reserved creator variants sync
        // backend/page: any folded name containing
        // creator or a TRY-OFF-NT spelling.
        // JV_V261 O.triumphant.k/admin/official
        // Jarvis reserved sync backend/page.
        // JV_V262 jarvis/official variants sync
        // backend/page: jarvis123, official123,
        // jarvis admin, thejarvis reserved;
        // ordinary jarvisfan/John123/Ada free.
        let raw262 = clean0
        let variant262 = raw262.range(
            of: "^(the)?(jarvis|official)"
                + "(official|jarvis|admin)?[0-9]*$",
            options: .regularExpression) != nil
            || clean.range(
                of: "^(the)?(jarvis|official)"
                    + "(official|jarvis|admin)?[0-9]*$",
                options: .regularExpression) != nil
        return variant262
            || clean.contains("jarvisadmin")
            || clean.contains("adminjarvis")
            || clean.contains("officialadmin")
            || clean.contains("adminofficial")
            || clean.contains("creator")
            || clean.contains("tryoffnt")
            || clean.contains("tpyoffnt")
            || clean.contains("trioffnt")
            || clean.contains("otriumphantk")
            || clean.contains("triumphantk")
            || clean.contains("officialjarvis")
            || clean.contains("jarvisofficial")
            || clean.hasPrefix("admin")
            || clean == "jarvis"
            || clean == "official"
    }
    static let reservedNicknameMessage =
        "That name is reserved for Jarvis's creator. " +
        "Pick another nickname."

    /// JV_V220 offline guest path: enter with no account and
    /// no data. Nickname is optional and saved on this iPhone
    /// only (Settings can edit it). Chat/VIP/server features
    /// still need phone+password sign-in; the trusted-device
    /// Keychain token is untouched. Google sign-in is not
    /// available in this iPhone build (honest, no fake button).
    @discardableResult
    func enterGuest(nickname rawNickname: String) -> Bool {
        let clean = rawNickname.trimmingCharacters(in: .whitespacesAndNewlines)
        // JV_V236 reserved creator nickname: rejected,
        // NOT saved, guest entry does not happen.
        if Self.isReservedNickname(clean) { return false }
        authGen243 += 1 // JV_V243 guest is newer
        if !clean.isEmpty { setNickname(clean) }
        needsNickname = nickname.isEmpty
        isGuest = true
        defaults.set(true, forKey: "jv_guest")
        if messages.isEmpty {
            let who = nickname.isEmpty ? "Friend" : nickname
            messages = [ChatMessage(id: UUID().uuidString, role: "jarvis",
                                    text: "Hello \(who). Guest mode is offline on this iPhone: local tools work, and chat needs phone number + password sign-in when you have data.",
                                    date: Date())]
            saveMessages()
        }
        return true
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

    private func post(path: String, body: [String: Any], auth: Bool,
                      explicitToken243: String? = nil) async throws -> [String: Any] {
        guard let url = URL(string: backend + path) else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // JV_SEC_V202: no edition header. Backend must ignore any
        // client edition claim and use Bearer account entitlement.
        // JV_V243 explicit captured token (logout /
        // refresh / redeem) never revokes or reads a
        // newer session that landed meanwhile.
        let bearer243 = explicitToken243 ?? token
        if auth && !bearer243.isEmpty {
            req.setValue("Bearer \(bearer243)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        req.timeoutInterval = 90
        let (data, response) = try await URLSession.shared.data(for: req)
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            // Surface the backend's own words (e.g. VIP code used/expired).
            // JV_V215: also carry the server error code (e.g.
            // account_exists / code_required / bad_login) so
            // callers can branch without parsing the message.
            let msg = (obj["error"] as? String) ?? "Server said \(http.statusCode). Try again."
            throw NSError(domain: "Jarvis", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: msg,
                                     "JVServerCode": (obj["code"] as? String) ?? ""])
        }
        return obj
    }

    private func get(path: String,
                     explicitToken243: String? = nil) async throws -> [String: Any] {
        guard let url = URL(string: backend + path) else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        let bearer243 = explicitToken243 ?? token // JV_V243
        if !bearer243.isEmpty {
            req.setValue("Bearer \(bearer243)", forHTTPHeaderField: "Authorization")
        }
        req.timeoutInterval = 90
        let (data, response) = try await URLSession.shared.data(for: req)
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            let msg = (obj["error"] as? String) ?? "Server said \(http.statusCode). Try again."
            throw NSError(domain: "Jarvis", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: msg])
        }
        return obj
    }

    // JV_VIP_REDEEM_V202: backend contracts (app.py vip_status/redeem_vip):
    // GET /vip/status (Bearer) -> {vip, forever, vip_until epoch|null,
    // creator, quotas, limits}; POST /vip/redeem {code} -> same +
    // {message, days_added}, or 400 {error, code} / 401 not signed in.
    private func applyVip(_ json: [String: Any]) {
        accountVIP = (json["vip"] as? Bool) ?? ((json["vip"] as? NSNumber)?.boolValue ?? false)
        vipForever = (json["forever"] as? Bool) ?? ((json["forever"] as? NSNumber)?.boolValue ?? false)
        vipUntil = (json["vip_until"] as? NSNumber)?.doubleValue ?? 0
        if !accountVIP { vipForever = false; vipUntil = 0 }
        vipCheckedAt = Date().timeIntervalSince1970
        // JV_SEC_V202: in-memory only, never persisted (forgeable).
        // Offline after relaunch = Normal until /vip/status answers.
        for k in ["jv_vip", "jv_vip_forever", "jv_vip_until", "jv_vip_checked"] {
            defaults.removeObject(forKey: k)
        }
        // JV_V208: the server just said this account is not VIP
        // (expired code / Normal). A premium voice choice and the
        // VIP Morning Brief notification must not survive that:
        // reset the voice to Butler (included in Normal and VIP)
        // and cancel the pending Morning Brief notification.
        // The private VIP edition keeps both (isVIP stays true).
        if !isVIP {
            if voiceName != "Butler" {
                voiceName = "Butler"
                defaults.set("Butler", forKey: "jv_voice_name")
            }
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(
                    withIdentifiers: ["jarvis-morning-brief"])
        } else {
            // JV_V208: VIP confirmed by the server (launch refresh
            // or redeem): (re)schedule the single next Morning
            // Brief occurrence, bounded by the VIP expiry below.
            scheduleMorningBriefNotification()
        }
    }

    // MARK: Morning Brief notification (JV_V208, expiry-safe)
    // The old repeating daily trigger kept firing after a redeemed
    // VIP code expired. Now only the NEXT occurrence is scheduled
    // (repeats: false), and it is rescheduled on every app open /
    // VIP confirmation. A next occurrence at/after the VIP expiry
    // is never scheduled. Honest limit: if Jarvis is not opened
    // again, only that one next-morning notification fires.
    func prepareMorningBriefOnOpen() async {
        let pending = await UNUserNotificationCenter.current()
            .pendingNotificationRequests()
        let morning = pending.first(
            where: { $0.identifier == "jarvis-morning-brief" })
        if morning != nil
            && defaults.object(forKey: "jv_morning_enabled") == nil {
            // JV_V224 legacy pending request, setting never
            // saved: the user had it on, so remember that.
            // An explicit saved false is never overwritten.
            defaults.set(true, forKey: "jv_morning_enabled")
        }
        if Edition.isVIP {
            scheduleMorningBriefNotification()
        } else if let trigger = morning?.trigger
                    as? UNCalendarNotificationTrigger, trigger.repeats {
            // Legacy repeating trigger from an older build: it
            // would keep firing past VIP expiry, so cancel it
            // now; applyVip reschedules a single next occurrence
            // if /vip/status confirms VIP. A non-repeating
            // pending request was already expiry-bounded when
            // scheduled, so it may stay even if this open is
            // offline and VIP cannot be re-confirmed yet.
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(
                    withIdentifiers: ["jarvis-morning-brief"])
        }
    }

    func setMorningBriefEnabled(_ enabled: Bool, hour: Int, minute: Int) {
        defaults.set(enabled, forKey: "jv_morning_enabled")
        defaults.set(hour, forKey: "jv_morning_hour")
        defaults.set(minute, forKey: "jv_morning_minute")
        if enabled {
            scheduleMorningBriefNotification()
        } else {
            // JV_V225 explicit OFF: cancel, never prompt.
            morningNotificationStatus =
                "Morning Brief notification is off."
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(
                    withIdentifiers: ["jarvis-morning-brief"])
        }
    }

    /// JV_V224 Morning Brief default: unset means ON (the
    /// Tools toggle already showed true), an explicit saved
    /// false stays OFF. defaults.bool alone reads unset as
    /// false, so a fresh VIP never scheduled.
    var morningBriefEnabled: Bool {
        defaults.object(forKey: "jv_morning_enabled") == nil
            ? true : defaults.bool(forKey: "jv_morning_enabled")
    }

    func scheduleMorningBriefNotification() {
        let center = UNUserNotificationCenter.current()
        guard isVIP, morningBriefEnabled else {
            // JV_V225 explicit OFF (or not VIP) never
            // prompts for notification authorization.
            center.removePendingNotificationRequests(
                withIdentifiers: ["jarvis-morning-brief"])
            morningNotificationStatus = !morningBriefEnabled
                ? "Morning Brief notification is off."
                : "Morning Brief notification is VIP only."
            return
        }
        let hour = defaults.object(forKey: "jv_morning_hour") == nil
            ? 7 : defaults.integer(forKey: "jv_morning_hour")
        let minute = defaults.integer(forKey: "jv_morning_minute")
        var match = DateComponents()
        match.hour = hour
        match.minute = minute
        match.second = 0
        guard let next = Calendar.current.nextDate(
            after: Date(), matching: match,
            matchingPolicy: .nextTime) else { return }
        // Expiry bound: private edition / forever VIP has none;
        // a redeemed code ends at vipUntil; VIP with no vip_until
        // (e.g. birthday) is trusted for 24h from the server check,
        // same window serverVIP uses.
        if !Edition.isVIP && !vipForever {
            let expiry = vipUntil > 0 ? vipUntil : vipCheckedAt + 86400
            if next.timeIntervalSince1970 >= expiry {
                center.removePendingNotificationRequests(
                    withIdentifiers: ["jarvis-morning-brief"])
                morningNotificationStatus =
                    "Morning Brief notification not set: "
                    + "VIP ends before the next Morning "
                    + "Brief time."
                return
            }
        }
        let content = UNMutableNotificationContent()
        content.title = "Jarvis Morning Brief"
        content.body = "Tap to open your Morning Brief call inside Jarvis."
        content.sound = .default
        content.userInfo = ["jarvis_route": "morning-brief"]
        let when = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second], from: next)
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: when, repeats: false)
        let request = UNNotificationRequest(
            identifier: "jarvis-morning-brief",
            content: content, trigger: trigger)
        // JV_V225 fresh VIP, Morning default ON: when
        // authorization is notDetermined, ASK here. Both
        // launch (prepareMorningBriefOnOpen, private VIP
        // edition) and VIP confirm (applyVip, redeemed /
        // creator VIP) land in this function, and the
        // guard above already required enabled + VIP, so
        // explicit OFF and Normal never prompt. Schedule
        // after grant; denied gets an honest status
        // instead of the old silent no-schedule.
        center.getNotificationSettings { [weak self] settings in
            Task { @MainActor in
                guard let self else { return }
                // Re-check: OFF / VIP loss while reading
                // settings must not prompt or schedule.
                guard self.isVIP, self.morningBriefEnabled else {
                    center.removePendingNotificationRequests(
                        withIdentifiers: ["jarvis-morning-brief"])
                    if !self.morningBriefEnabled {
                        self.morningNotificationStatus =
                            "Morning Brief notification is off."
                    }
                    return
                }
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    center.removePendingNotificationRequests(
                        withIdentifiers: ["jarvis-morning-brief"])
                    center.add(request)
                    self.morningNotificationStatus =
                        "Morning Brief notification set for "
                        + String(format: "%02d:%02d", hour, minute)
                        + ". Tap it to open the call screen."
                case .notDetermined:
                    guard !self.morningAuthRequestInFlight
                    else { return }
                    self.morningAuthRequestInFlight = true
                    self.morningNotificationStatus =
                        "Asking iPhone for notification "
                        + "permission for your Morning Brief..."
                    center.requestAuthorization(
                        options: [.alert, .sound, .badge]
                    ) { [weak self] granted, _ in
                        Task { @MainActor in
                            guard let self else { return }
                            self.morningAuthRequestInFlight = false
                            if granted {
                                // Schedule after grant.
                                self.scheduleMorningBriefNotification()
                            } else {
                                center
                                    .removePendingNotificationRequests(
                                        withIdentifiers:
                                            ["jarvis-morning-brief"])
                                self.morningNotificationStatus =
                                    "Notifications are off for "
                                    + "Jarvis, so the Morning "
                                    + "Brief notification cannot "
                                    + "ring. Turn them on in "
                                    + "Settings, Notifications, "
                                    + "Jarvis."
                            }
                        }
                    }
                case .denied:
                    center.removePendingNotificationRequests(
                        withIdentifiers: ["jarvis-morning-brief"])
                    self.morningNotificationStatus =
                        "Notifications are off for Jarvis, so "
                        + "the Morning Brief notification "
                        + "cannot ring. Turn them on in "
                        + "Settings, Notifications, Jarvis."
                @unknown default:
                    center.removePendingNotificationRequests(
                        withIdentifiers: ["jarvis-morning-brief"])
                    self.morningNotificationStatus =
                        "Notification permission is not "
                        + "available, so the Morning Brief "
                        + "notification cannot ring."
                }
            }
        }
    }

    /// Refresh account VIP from the server. Offline keeps the cache;
    /// a 401 (token no longer valid) clears it.
    func refreshVipStatus() async {
        guard !token.isEmpty else { return }
        // JV_V243 capture token+generation: apply or
        // clear VIP only for the same session.
        let gen243 = authGen243
        let start243 = token
        do {
            let json = try await get(
                path: "/vip/status",
                explicitToken243: start243)
            guard authCurrent243(gen243, start243)
            else { return }
            applyVip(json)
        } catch let e as NSError where e.code == 401 {
            if authCurrent243(gen243, start243) {
                applyVip(["vip": false])
            }
        } catch {
            // Network/server asleep: keep cached VIP, recheck later.
        }
    }

    /// Redeem a one-account VIP code. Returns the server message.
    func redeemVip(code rawCode: String) async throws -> String {
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else {
            throw NSError(domain: "Jarvis", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "Enter your VIP code first."])
        }
        if token.isEmpty { throw NSError(domain: "Jarvis", code: 401, userInfo: [NSLocalizedDescriptionKey: "Sign in with your phone number and password first."]) }
        // JV_V243 redeem only the captured session.
        let gen243 = authGen243
        let start243 = token
        let json = try await post(path: "/vip/redeem", body: ["code": code], auth: true,
                                  explicitToken243: start243)
        guard authCurrent243(gen243, start243) else {
            throw signInChanged243
        }
        applyVip(json)
        // JV_V208: success means the SERVER turned VIP on for this
        // account. The private edition file alone (isVIP) must
        // never make a failed/empty redeem look successful.
        guard serverVIP else {
            throw NSError(domain: "Jarvis", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "That VIP code did not turn VIP on. Check it well, or ask TRY-OFF-NT."])
        }
        return (json["message"] as? String) ?? "VIP is ON."
    }

    /// JV_V208 Morning Brief content: GET /briefing?morning=1.
    /// Backend contract: VIP gets {morning_text, text, plan_text};
    /// Normal gets {locked: true, text: lock words} with no brief
    /// content. Throws the honest words on lock/failure so the
    /// call screen never pretends a brief arrived.
    func morningBrief() async throws -> String {
        if token.isEmpty { throw NSError(domain: "Jarvis", code: 401, userInfo: [NSLocalizedDescriptionKey: "Sign in with your phone number and password first."]) }
        let json = try await get(path: "/briefing?morning=1")
        let locked = (json["locked"] as? Bool)
            ?? ((json["locked"] as? NSNumber)?.boolValue ?? false)
        let text = ((json["morning_text"] as? String)
            ?? (json["text"] as? String)
            ?? (json["plan_text"] as? String) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if locked {
            throw NSError(domain: "Jarvis", code: 5,
                          userInfo: [NSLocalizedDescriptionKey:
                            text.isEmpty
                              ? "Morning Brief is VIP. VIP Unlimited is $5 - DM TRY-OFF-NT."
                              : text])
        }
        guard !text.isEmpty else {
            throw NSError(domain: "Jarvis", code: 6,
                          userInfo: [NSLocalizedDescriptionKey:
                            "Jarvis server sent an empty Morning Brief. Check your data and tap Try again."])
        }
        return JarvisText.clean(text)
    }

    // JV_V233 login order: first screen is Continue with
    // Google AND number + password where Google exists; this
    // iPhone build has no Google sign-in yet (honest copy in
    // LoginView), so number + password is shown. An SMS code
    // is ONLY for trouble signing in / forgot password, never
    // a routine step. The device token from register/login is the
    // trusted-device token: stored in the Keychain, reopening
    // needs no password until logout/delete/revoke.
    struct PhoneLoginOutcome {
        var needsCode: Bool
        var message: String
    }

    private func boolValue(_ v: Any?) -> Bool {
        (v as? Bool) ?? ((v as? NSNumber)?.boolValue ?? false)
    }

    private func applyPhonePayload(_ json: [String: Any],
                                   fallbackPhone: String,
                                   gen243: Int,
                                   start243: String) async throws {
        // JV_V243 stale phone payload never overwrites
        // a newer session.
        guard authCurrent243(gen243, start243) else {
            throw signInChanged243
        }
        let newToken = (json["device_token"] as? String)
            ?? (json["token"] as? String)
            ?? (json["access_token"] as? String) ?? ""
        guard !newToken.isEmpty else {
            throw NSError(domain: "Jarvis", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Jarvis server did not send a sign-in token. Check data and try again."])
        }
        token = newToken
        isGuest = false
        defaults.removeObject(forKey: "jv_guest")
        JVKeychain.save(newToken)
        defaults.removeObject(forKey: "jv_token")
        phone = (json["phone"] as? String) ?? fallbackPhone
        defaults.set(phone, forKey: "jv_phone")
        if let nick = json["nickname"] as? String, !nick.isEmpty {
            setNickname(nick)
        }
        if let rec = json["recovery_email"] as? String {
            recoveryEmail = rec
            defaults.set(rec, forKey: "jv_recovery_email")
        } else if json.keys.contains("recovery_email") {
            // JV_V238 present-null clears the previous
            // account's backup email (account switch /
            // resume); an absent key leaves it untouched.
            recoveryEmail = ""
            defaults.removeObject(forKey: "jv_recovery_email")
        }
        needsNickname = boolValue(json["needs_nickname"])
            || nickname.isEmpty
        // JV_V243 this payload is now the session;
        // bump so older in-flight work drops, then
        // greet only if still this token afterwards.
        authGen243 += 1
        let appliedGen243 = authGen243
        await refreshVipStatus()
        guard authGen243 == appliedGen243,
              token == newToken else { return }
        if messages.isEmpty {
            let who = nickname.isEmpty ? "Friend" : nickname
            messages = [ChatMessage(id: UUID().uuidString, role: "jarvis",
                                    text: "Hello \(who). I am Jarvis, at your service. Ask me anything, or tap Live and talk to me.",
                                    date: Date())]
            saveMessages()
        }
    }

    /// JV_V215 reconcile (anti-enumeration backend):
    /// phone/start account_exists is always null and next is
    /// constant, so neither chooses login vs register.
    /// Number+password always calls register FIRST (with the
    /// SMS code on the code step: a valid code signs an
    /// existing account in and creates a new one). Only a
    /// 409 account_exists falls back to login with the same
    /// password; a bad_login there is a real password
    /// mismatch. code_required (SMS configured, no code
    /// used) also tries login so an existing account with
    /// the right password still gets in, while a new account
    /// honestly needs the code. JV_V235 the typed nickname
    /// IS sent in the register payload (backend accepts
    /// it): a NEW account with a reserved nickname is
    /// rejected with the server words and nothing is saved
    /// locally; an existing account with the correct
    /// password signs in even if the typed nickname is
    /// reserved (backend ignores it, stored nickname wins).
    /// With SMS configured+sent everyone gets the code step;
    /// the code is then sent to register WITHOUT calling
    /// start again (a second start would mint a new code
    /// and kill the first).
    func phoneSignIn(phone rawPhone: String, password: String,
                     code rawCode: String,
                     nickname rawNickname: String = "") async throws -> PhoneLoginOutcome {
        let cleanPhone = rawPhone.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCode = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanPhone.filter({ $0.isNumber }).count >= 7 else {
            throw NSError(domain: "Jarvis", code: 7,
                          userInfo: [NSLocalizedDescriptionKey: "Enter a valid phone number, e.g. 0803 123 4567 or +2348031234567."])
        }
        guard password.count >= 8 else {
            throw NSError(domain: "Jarvis", code: 8,
                          userInfo: [NSLocalizedDescriptionKey: "Password must be at least 8 characters. New here? The password you enter becomes your password."])
        }
        let (gen243, start243) = beginAuth243() // JV_V243
        var body: [String: Any] = ["phone": cleanPhone,
                                   "password": password,
                                   "device_label": "iPhone"]
        // JV_V235 nickname rides the register payload only;
        // the login fallback below sends no nickname.
        let cleanNickname = rawNickname
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanNickname.isEmpty {
            body["nickname"] = cleanNickname
        }
        var loginBody = body
        loginBody.removeValue(forKey: "nickname")
        if !cleanCode.isEmpty {
            var registerBody = body
            registerBody["code"] = cleanCode
            do {
                let json = try await post(path: "/auth/phone/register",
                                          body: registerBody, auth: false)
                try await applyPhonePayload(json, fallbackPhone: cleanPhone,
                                            gen243: gen243, start243: start243)
            } catch let e as NSError where e.code == 409 {
                // Number already has an account: password signs in.
                try await loginFallback215(body: loginBody,
                                           cleanPhone: cleanPhone,
                                           afterCodeRequired: false,
                                           gen243: gen243, start243: start243)
            }
            return PhoneLoginOutcome(needsCode: false, message: "")
        }
        // JV_V233 no phone/start, no routine SMS code:
        // register first (new account created, number
        // unverified), existing account 409s into login.
        do {
            let json = try await post(path: "/auth/phone/register",
                                      body: body, auth: false)
            try await applyPhonePayload(json, fallbackPhone: cleanPhone,
                                            gen243: gen243, start243: start243)
        } catch let e as NSError where e.code == 409 {
            try await loginFallback215(body: loginBody,
                                       cleanPhone: cleanPhone,
                                       afterCodeRequired: false,
                                       gen243: gen243, start243: start243)
        }
        return PhoneLoginOutcome(needsCode: false, message: "")
    }

    private func loginFallback215(body: [String: Any],
                                  cleanPhone: String,
                                  afterCodeRequired: Bool,
                                  gen243: Int,
                                  start243: String) async throws {
        // JV_V243 stale fallback drops before login.
        guard authCurrent243(gen243, start243) else {
            throw signInChanged243
        }
        do {
            let json = try await post(path: "/auth/phone/login",
                                      body: body, auth: false)
            try await applyPhonePayload(json, fallbackPhone: cleanPhone,
                                            gen243: gen243, start243: start243)
        } catch let e as NSError {
            if afterCodeRequired {
                // New number (needs the code) or existing
                // account, wrong password: the backend will
                // not say which, so neither do we.
                throw NSError(domain: "Jarvis", code: e.code,
                              userInfo: [NSLocalizedDescriptionKey: "That password does not match this number. Check your password and try again, or tap Trouble signing in? / Forgot password."])
            }
            if e.code == 401
                || (e.userInfo["JVServerCode"] as? String) == "bad_login" {
                throw NSError(domain: "Jarvis", code: 401,
                              userInfo: [NSLocalizedDescriptionKey: "That password does not match this number. Check your password and try again."])
            }
            throw e
        }
    }

    // JV_V217 iOS parity (labels stay build273, local only):
    // forgot/reset + change password, same backend contract
    // as Android/web. JV_V235 forgot is one generic
    // conditional answer for every number (existing/
    // unknown, sent/quota-finished/failed): sms_configured
    // shows the same reset step and the same conditional
    // words, never a distinct quota result. With no SMS
    // set up there is no code coming and no fake reset.
    struct PhoneForgotOutcome {
        var canReset: Bool
        var message: String
    }

    func phoneForgot(phone rawPhone: String) async throws -> PhoneForgotOutcome {
        let cleanPhone = rawPhone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanPhone.filter({ $0.isNumber }).count >= 7 else {
            throw NSError(domain: "Jarvis", code: 7,
                          userInfo: [NSLocalizedDescriptionKey: "Enter your phone number first, then tap Trouble signing in? / Forgot password."])
        }
        let json = try await post(path: "/auth/phone/forgot",
                                  body: ["phone": cleanPhone], auth: false)
        let message = (json["message"] as? String) ?? ""
        if boolValue(json["sms_configured"]) && boolValue(json["can_reset"]) {
            return PhoneForgotOutcome(
                canReset: true,
                message: message.isEmpty
                    ? "If this number has a Jarvis account and a reset code was sent, check your SMS for it. It expires in 10 minutes. If no code arrives, the free SMS codes may have finished for now, or the SMS may not have sent: wait a while and try again, or use your number + password instead. Jarvis cannot confirm whether this number has an account or whether a code was sent."
                    : message)
        }
        // Honest no-SMS: no code is coming, password cannot
        // be reset from here. Server words first.
        return PhoneForgotOutcome(
            canReset: false,
            message: message.isEmpty
                ? "SMS is not set up on this server yet, so Jarvis cannot send a reset code and cannot reset your password for you. If you are still signed in on a trusted device, change the password in Settings there; otherwise contact the creator, TRY-OFF-NT."
                : message)
    }

    /// Code + new password -> POST /auth/phone/verify with
    /// purpose "reset". Success signs this iPhone in as a
    /// trusted device (new Keychain token); the server
    /// revokes the other devices. A wrong/expired code or
    /// weak new password throws the server words and the
    /// password is not reset - never a fake success.
    func phoneResetPassword(phone rawPhone: String, code rawCode: String,
                            newPassword: String) async throws {
        let cleanPhone = rawPhone.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCode = rawCode.filter { !$0.isWhitespace }
        guard cleanPhone.filter({ $0.isNumber }).count >= 7 else {
            throw NSError(domain: "Jarvis", code: 7,
                          userInfo: [NSLocalizedDescriptionKey: "Enter a valid phone number, e.g. 0803 123 4567 or +2348031234567."])
        }
        guard !cleanCode.isEmpty else {
            throw NSError(domain: "Jarvis", code: 10,
                          userInfo: [NSLocalizedDescriptionKey: "Enter the SMS reset code."])
        }
        guard newPassword.count >= 8 && newPassword.count <= 128 else {
            throw NSError(domain: "Jarvis", code: 8,
                          userInfo: [NSLocalizedDescriptionKey: "Choose a new password between 8 and 128 characters."])
        }
        let (gen243, start243) = beginAuth243() // JV_V243
        let json = try await post(path: "/auth/phone/verify",
                                  body: ["phone": cleanPhone,
                                         "code": cleanCode,
                                         "purpose": "reset",
                                         "new_password": newPassword,
                                         "device_label": "iPhone"],
                                  auth: false)
        try await applyPhonePayload(json, fallbackPhone: cleanPhone,
                                            gen243: gen243, start243: start243)
    }

    /// Settings change password (signed in): current + new
    /// (8 to 128) -> POST /auth/phone/change-password with
    /// the trusted-device Bearer token. This iPhone stays
    /// signed in (Keychain token untouched); the server
    /// revokes other devices. Wrong current password, weak
    /// new password or no phone password throws the server
    /// words; success is claimed only when the server says
    /// password_changed/ok.
    func changePassword(currentPassword: String,
                        newPassword: String) async throws -> String {
        guard !token.isEmpty else {
            throw NSError(domain: "Jarvis", code: 401,
                          userInfo: [NSLocalizedDescriptionKey: "You are not signed in with a phone number on this iPhone, so there is no password to change here. Sign in with phone number first."])
        }
        guard !currentPassword.isEmpty else {
            throw NSError(domain: "Jarvis", code: 11,
                          userInfo: [NSLocalizedDescriptionKey: "Enter your current password."])
        }
        guard newPassword.count >= 8 && newPassword.count <= 128 else {
            throw NSError(domain: "Jarvis", code: 8,
                          userInfo: [NSLocalizedDescriptionKey: "New password must be between 8 and 128 characters."])
        }
        let json = try await post(path: "/auth/phone/change-password",
                                  body: ["current_password": currentPassword,
                                         "new_password": newPassword],
                                  auth: true)
        guard boolValue(json["password_changed"]) || boolValue(json["ok"]) else {
            throw NSError(domain: "Jarvis", code: 12,
                          userInfo: [NSLocalizedDescriptionKey: "Password was not changed. Check your current password and try again."])
        }
        // Trusted stays: token/Keychain deliberately untouched.
        let revoked = (json["devices_revoked"] as? NSNumber)?.intValue ?? 0
        if revoked > 0 {
            return "Password changed. This trusted device stays signed in - no password needed here. Other devices were signed out (\(revoked) revoked); they need the new password."
        }
        return "Password changed. This trusted device stays signed in - no password needed here. No other devices were signed in."
    }

    /// JV_V235 Settings > Account backup email: POST
    /// /auth/recovery-email with the trusted-device token.
    /// Save-only and honest: no email-send provider exists,
    /// so Jarvis cannot email a code today and never claims
    /// one was sent. Throws the server words on failure;
    /// the saved address is kept only on server success.
    func saveRecoveryEmail(_ rawEmail: String) async throws -> String {
        guard !token.isEmpty else {
            throw NSError(domain: "Jarvis", code: 401,
                          userInfo: [NSLocalizedDescriptionKey: "Sign in with your phone number and password first, then save your backup email here."])
        }
        let email = rawEmail
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard email.contains("@"), email.contains("."),
              !email.contains(" ") else {
            throw NSError(domain: "Jarvis", code: 13,
                          userInfo: [NSLocalizedDescriptionKey: "Enter a valid backup email, e.g. you@example.com."])
        }
        // JV_V241 capture the session: if logout /
        // account switch landed while saving, the
        // completion must not paint this account's
        // backup email onto the new session.
        let session241 = token
        let json = try await post(path: "/auth/recovery-email",
                                  body: ["email": email],
                                  auth: true)
        guard token == session241 else {
            throw NSError(domain: "Jarvis", code: 15,
                          userInfo: [NSLocalizedDescriptionKey: "Your sign-in changed while saving, so the backup email was not kept here. Sign in again and save it."])
        }
        guard boolValue(json["ok"])
                || boolValue(json["email_backup_saved"]) else {
            throw NSError(domain: "Jarvis", code: 14,
                          userInfo: [NSLocalizedDescriptionKey: "Backup email was not saved. Try again."])
        }
        recoveryGen241 += 1 // JV_V241 stale resume guard
        recoveryEmail = (json["recovery_email"] as? String) ?? email
        defaults.set(recoveryEmail, forKey: "jv_recovery_email")
        return (json["message"] as? String)
            ?? "Backup email saved. Email sending is not set up yet, so Jarvis cannot email you a code today; use number + password, or the SMS trouble code if SMS is set up."
    }

    /// Trusted device reopen: Keychain token resumes with no
    /// password. Offline keeps the token; a 401 (revoked /
    /// logged out elsewhere / deleted) clears it so the phone
    /// login screen comes back.
    func resumeTrustedDevice() async {
        guard !token.isEmpty else { return }
        // JV_V241 capture token + recovery generation:
        // drop the answer if the session changed in
        // flight, clear on 401 only the same token,
        // and never let a stale resume revert a
        // just-saved backup email.
        let token241 = token
        let gen241 = recoveryGen241
        do {
            let json = try await post(path: "/auth/device/resume",
                                      body: [:], auth: true)
            guard token == token241 else { return }
            if let p = json["phone"] as? String, !p.isEmpty {
                phone = p
                defaults.set(p, forKey: "jv_phone")
            }
            if let nick = json["nickname"] as? String, !nick.isEmpty {
                setNickname(nick)
            }
            if recoveryGen241 == gen241 {
                if let rec = json["recovery_email"] as? String {
                    recoveryEmail = rec
                    defaults.set(rec, forKey: "jv_recovery_email")
                } else if json.keys.contains("recovery_email") {
                    // JV_V238 present-null clears the previous
                    // account's backup email (account switch /
                    // resume); an absent key leaves it untouched.
                    recoveryEmail = ""
                    defaults.removeObject(forKey: "jv_recovery_email")
                }
            }
            needsNickname = boolValue(json["needs_nickname"])
                || nickname.isEmpty
        } catch let e as NSError where e.code == 401 {
            // JV_V241 clear only the token that got 401.
            if token == token241 {
                clearSession(deleteData: false)
            }
        } catch {
            // Network/server asleep: stay signed in on this
            // trusted device and recheck on the next open.
        }
    }

    private func clearSession(deleteData: Bool) {
        authGen243 += 1 // JV_V243 stale work drops
        isGuest = false
        defaults.removeObject(forKey: "jv_guest")
        token = ""
        JVKeychain.delete()
        defaults.removeObject(forKey: "jv_token")
        nickname = ""
        defaults.removeObject(forKey: "jv_nickname")
        recoveryEmail = ""
        defaults.removeObject(forKey: "jv_recovery_email")
        needsNickname = false
        applyVip(["vip": false])
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(
                withIdentifiers: ["jarvis-morning-brief"])
        if deleteData {
            phone = ""
            defaults.removeObject(forKey: "jv_phone")
            messages = []
            saveMessages()
        }
    }

    /// Logout revokes this device on the server (best effort)
    /// and always clears the trusted token from the Keychain,
    /// so reopening asks for number + password again.
    func logout() async {
        // JV_V243 revoke only the captured token and
        // clear only if it is still the session: a
        // newer sign-in during logout is preserved.
        let gen243 = authGen243
        let start243 = token
        if !start243.isEmpty {
            _ = try? await post(path: "/auth/logout",
                                body: [:], auth: true,
                                explicitToken243: start243)
        }
        guard authCurrent243(gen243, start243) else {
            return
        }
        clearSession(deleteData: false)
    }

    /// Delete account for good; clears token, nickname, phone
    /// and chat on this iPhone. Throws the server words and
    /// keeps the session if the server refuses.
    func deleteAccount() async throws {
        if token.isEmpty {
            throw NSError(domain: "Jarvis", code: 401,
                          userInfo: [NSLocalizedDescriptionKey: "Guest mode has no account to delete. Log out to leave guest mode, or sign in with phone number and password first."])
        }
        // JV_V243 delete only the captured session;
        // never clear a newer sign-in afterwards.
        let gen243 = authGen243
        let start243 = token
        _ = try await post(path: "/auth/delete-account",
                           body: ["confirm": true], auth: true,
                           explicitToken243: start243)
        guard authCurrent243(gen243, start243) else {
            throw signInChanged243
        }
        clearSession(deleteData: true)
    }

    /// Nickname is optional later (Settings), saved to the
    /// account so Jarvis uses it on every device.
    func saveNickname(_ name: String) async throws {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            // JV_V220 nickname is optional: guest/no-token may
            // clear it locally; an account nickname stays set.
            if token.isEmpty {
                setNickname("")
                needsNickname = true
                return
            }
            throw NSError(domain: "Jarvis", code: 9,
                          userInfo: [NSLocalizedDescriptionKey: "Nickname must not be empty."])
        }
        // JV_V236 guest (no token) Settings save: the
        // reserved creator nickname is rejected locally
        // and never saved. Signed-in saves are also
        // checked by the server; a stored reserved name
        // the account already holds is left alone.
        if Self.isReservedNickname(clean)
            && !Self.isReservedNickname(nickname) {
            throw NSError(
                domain: "Jarvis", code: 10,
                userInfo: [NSLocalizedDescriptionKey:
                    Self.reservedNicknameMessage])
        }
        if !token.isEmpty {
            _ = try await post(path: "/auth/nickname",
                               body: ["nickname": clean], auth: true)
        }
        setNickname(clean)
        needsNickname = false
    }

    func send(_ rawText: String) async -> String {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        messages.append(ChatMessage(id: UUID().uuidString, role: "user", text: text, date: Date()))
        saveMessages()
        thinking = true
        defer { thinking = false }
        do {
            if token.isEmpty { throw NSError(domain: "Jarvis", code: 401, userInfo: [NSLocalizedDescriptionKey: isGuest ? "Guest mode is offline on this iPhone, so chat needs sign-in. Leave guest mode in Settings, then sign in with phone number and password." : "Sign in with your phone number and password first."]) }
            let json = try await post(path: "/chat", body: [
                "client_msg_id": UUID().uuidString,
                "message": text,
                "provider": effectiveBrain.rawValue,
                "deep_think": effectiveDeepThink,
                "web_search": effectiveWebSearch,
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

    /// JV_V220 speech-only clean: before speaking, strip
    /// links/domains (incl. hxxp and "dot" forms), emails,
    /// labelled codes/OTP/passwords, phone numbers, standalone
    /// OTP-like digit runs and emojis. Display text from
    /// clean() above is unchanged, so bubbles keep the facts
    /// and Jarvis never reads secrets or links aloud.
    static func speechClean(_ s: String) -> String {
        var t = clean(s)
        func strip(_ pattern: String, _ template: String = " ") {
            if let regex = try? NSRegularExpression(
                pattern: pattern, options: [.caseInsensitive]) {
                t = regex.stringByReplacingMatches(
                    in: t, range: NSRange(t.startIndex..., in: t),
                    withTemplate: template)
            }
        }
        // JV_V221 broad TLDs (Android/page union): plain-core
        // TLDs may use comma/spaced-dot forms; English-word
        // TLDs (me/in/us/be/ai) and the fresh word/ccTLD list
        // (digital, network, gg, tech, web, chat, social,
        // ...) only strip in dotted / "dot" forms, with the
        // Android guards, so normal sentences stay spoken:
        // "hello, world", "Lagos, technology hub",
        // "Lagos, in Nigeria", "Science. Technology is
        // useful" and "Dr. Smith paid 4.5 at 5.30pm" survive,
        // while evil.digital / "evil dot gg" / "evil .
        // technology" / "evil, xyz" strip whole.
        let tldPlainCore = "com|net|org|ng|co|io|ly|xyz|top|click|online|site|live|info|biz|"
            + "app|link|gov|edu|uk|de|fr|ca|au|nz|jp|sg|ae|za|eg|ke|gh|br|mx|es|"
            + "it|nl|ru|tk|ml|ga|cf|gq|pw|su|cc|ws|buzz|icu|fun|vip|club|store|"
            + "shop|example|finance|zip|dev|mov|bank|onion|museum|gl|tv"
        let tldFresh = "technology|tech|digital|network|systems|software|computer|"
            + "computers|cloud|hosting|website|web|internet|email|chat|social|"
            + "community|forum|blog|blogs|news|media|video|videos|photo|photos|"
            + "gallery|art|design|studio|agency|marketing|business|company|"
            + "group|global|services|service|support|help|center|centre|city|"
            + "world|today|life|family|health|healthcare|medical|clinic|doctor|"
            + "dental|pharmacy|school|education|university|academy|training|"
            + "courses|college|institute|money|cash|credit|loan|loans|insurance|"
            + "legal|lawyer|attorney|financial|capital|investments|investment|"
            + "fund|market|markets|exchange|trading|trade|deals|sale|discount|"
            + "free|gifts|gift|fashion|beauty|salon|fitness|travel|flights|"
            + "flight|hotel|hotels|tours|tour|tickets|ticket|events|event|"
            + "wedding|flowers|food|restaurant|cafe|coffee|kitchen|recipes|home|"
            + "house|properties|property|estate|rentals|rental|homes|land|place|"
            + "space|zone|energy|solar|green|eco|farm|construction|engineering|"
            + "solutions|solution|consulting|management|enterprise|industries|"
            + "equipment|tools|parts|supplies|repair|cleaning|plumbing|cars|car|"
            + "auto|autos|bike|bikes|boats|boat|games|game|play|music|movie|"
            + "movies|show|shows|watch|stream|streaming|download|downloads|data|"
            + "security|privacy|protect|safe|safety|review|reviews|guide|wiki|"
            + "directory|jobs|job|career|careers|work|works|team|teams|people|"
            + "name|names|account|accounts|login|payment|payments|pay|billing|"
            + "order|orders|delivery|shipping|express|logistics|transport|"
            + "storage|mortgage|realty|villas|apartments|condos|holiday|"
            + "vacations|cruises|party|guru|expert|experts|pro|best|new|now|one|"
            + "plus|max|win|bid|racing|science|date|faith|accountant|gdn|sbs|"
            + "cfd|bond|monster|quest|lol|mom|dad|baby|kids|men|women|ngo|"
            + "foundation|charity|vote|pub|bar|beer|wine|casino|poker|bet|"
            + "betting|gaming|sport|sports|football|soccer|basketball|baseball|"
            + "hockey|tennis|golf|run|yoga|dance|band|rocks|audio|radio|fm|gg|"
            + "sh|ch|se|fi|dk|pl|cz|sk|hu|ro|bg|hr|rs|si|lt|lv|ee|ie|pt|gr|tr|"
            + "il|sa|qa|kw|om|bh|jo|lb|pk|bd|lk|np|mm|kh|vn|th|id|ph|tw|hk|kr|"
            + "cn|ar|cl|pe|ve|uy|py|bo|ec|gt|cu|pr|jm|tt|bs|bz|gy|sr|ma|dz|tn|"
            + "et|ug|tz|rw|sn|ci|cm|ao|mz|zm|zw|bw|na|mu|mg|page|photography|"
            + "graphics|advertising|productions|clothing|boutique|jewelry|"
            + "florist|pizza|catering|holidays|tax|ventures|holdings|partners|"
            + "enterprises|international|motorcycle|electrical|builders|"
            + "contractors|protection|organic|garden|pet|pets|dog|cat|vet|toys|"
            + "film|theatre|theater|church|dating|singles|love|adult|cam|tube|"
            + "coupons|promo|bitcoin|crypto|forex|gold|diamonds|luxury|premium|"
            + "ninja|cool|feedback|care|domains|analytics|gadget|mobile|phone|"
            + "phones|watches|shoes|furniture|interior|lighting|bath|toilet|"
            + "shower|pool|spa|massage|makeup|hair|skin|nails|tattoo|piercing|"
            + "piercings|ink|accountants|funds|insure|broker|brokers|trader|"
            + "traders|cricket|rugby|boxing|race|yacht|marine|air|airlines|"
            + "airport|airports|rail|railway|town|village|county|state|states|"
            + "region|africa|asia|europe|america|americas|oceania|london|paris|"
            + "tokyo|berlin|madrid|rome|lagos|abuja|nigeria|ghana|kenya|india|"
            + "china|japan|korea|sciences|research|lab|labs|earth|planet|star|"
            + "stars|moon|sun|ocean|sea|river|mountain|forest|desert|island|"
            + "islands|beach|book|books|author|authors|writer|writers|poetry|"
            + "library|libraries|museums|history|musical|musicals|concert|"
            + "concerts|festival|festivals|cinema|films|galleries|designs|"
            + "designer|designers|style|styles|salons|spas"
        let tld = "(?:" + tldPlainCore + "|me|in|us|be|ai|"
            + tldFresh + ")"
        let tldPlain = "(?:" + tldPlainCore + ")"
        let tldFreshGroup = "(?:" + tldFresh + ")"
        func stripCS(_ pattern: String, _ template: String) {
            // Case-sensitive: spaced-dot TLD must be lowercase
            // as written, so a new sentence is never joined.
            if let regex = try? NSRegularExpression(pattern: pattern) {
                t = regex.stringByReplacingMatches(
                    in: t, range: NSRange(t.startIndex..., in: t),
                    withTemplate: template)
            }
        }
        let stopWords: Set<String> = ["the", "a", "an", "this",
            "that", "it", "is", "in", "on", "at", "to", "of",
            "and", "or", "but", "my", "your", "our", "hello",
            "thanks"]
        // Host+TLD obfuscated forms become a plain dotted host
        // (then the bare-domain strip removes it), unless the
        // host is an ordinary sentence word.
        func hostGuarded(_ pattern: String,
                         caseInsensitive: Bool = true) {
            guard let regex = try? NSRegularExpression(
                pattern: pattern,
                options: caseInsensitive ? [.caseInsensitive] : [])
            else { return }
            let ns = t as NSString
            var out = ""
            var last = 0
            for m in regex.matches(
                in: t, range: NSRange(location: 0, length: ns.length)) {
                out += ns.substring(with: NSRange(
                    location: last, length: m.range.location - last))
                let host = ns.substring(with: m.range(at: 1))
                let tldPart = ns.substring(with: m.range(at: 2))
                out += stopWords.contains(host.lowercased())
                    ? ns.substring(with: m.range)
                    : "\(host).\(tldPart)"
                last = m.range.location + m.range.length
            }
            out += ns.substring(from: last)
            t = out
        }
        // "evil dot technology" / "www dot evil dot gg":
        // dotted only when it starts with www or ends in a
        // known TLD (never "in": "put dot in the box" stays
        // spoken) and never after a sentence word.
        func dotWordHosts() {
            guard let regex = try? NSRegularExpression(
                pattern: "\\b[a-z0-9-]+(?:\\s+dot\\s+[a-z0-9-]+)+\\b",
                options: [.caseInsensitive]),
                  let tldRegex = try? NSRegularExpression(
                pattern: "^" + tld + "$") else { return }
            let ns = t as NSString
            var out = ""
            var last = 0
            for m in regex.matches(
                in: t, range: NSRange(location: 0, length: ns.length)) {
                out += ns.substring(with: NSRange(
                    location: last, length: m.range.location - last))
                let whole = ns.substring(with: m.range)
                // Split on " dot " only, so hyphenated hosts
                // ("my-site dot com") stay one part.
                var parts: [String] = []
                if let sep = try? NSRegularExpression(
                    pattern: "\\s+dot\\s+",
                    options: [.caseInsensitive]) {
                    let wns = whole as NSString
                    var start = 0
                    for sm in sep.matches(
                        in: whole,
                        range: NSRange(location: 0, length: wns.length)) {
                        parts.append(wns.substring(with: NSRange(
                            location: start,
                            length: sm.range.location - start)))
                        start = sm.range.location + sm.range.length
                    }
                    parts.append(wns.substring(from: start))
                } else {
                    parts = [whole]
                }
                let lastPart = (parts.last ?? "").lowercased()
                let isHost = parts.count > 1
                    && !stopWords.contains(parts[0].lowercased())
                    && (parts[0].lowercased() == "www"
                        || (lastPart != "in"
                            && tldRegex.firstMatch(
                                in: lastPart,
                                range: NSRange(lastPart.startIndex...,
                                               in: lastPart)) != nil))
                out += isHost ? parts.joined(separator: ".") : whole
                last = m.range.location + m.range.length
            }
            out += ns.substring(from: last)
            t = out
        }
        // Bracket dot/at forms: evil[dot]technology, ada(at)evil.gg
        strip("\\[\\.\\]|\\(\\.\\)|\\{\\.\\}|\\[dot\\]|\\(dot\\)|\\{dot\\}", ".")
        strip("\\s*(?:\\[at\\]|\\(at\\)|\\{at\\})\\s*", "@")
        // Comma form, plain-core TLDs only (fresh word-TLDs
        // excluded, so "Lagos, technology hub" stays spoken).
        hostGuarded("\\b([a-z0-9-]{2,})\\s*,\\s*(" + tldPlain + ")\\b")
        // Attached dot: "evil dottechnology".
        hostGuarded("\\b([a-z0-9-]{2,})\\s+dot(" + tld + ")\\b")
        strip("\\b([a-z0-9-]{3,})dot(com|net|org|technology|digital|network|solutions|company|business|services|website|internet|education|university|healthcare|insurance|marketing|community|streaming|download|security)\\b", "$1.$2")
        dotWordHosts()
        strip("\\bwww\\s*\\.\\s*", "www.")
        // Spaced dots, plain-core: a space must touch the dot
        // and the TLD must be lowercase as written.
        for _ in 0..<4 {
            stripCS("\\b([A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)*)"
                + "(?:\\s+\\.\\s*|\\s*\\.\\s+)(" + tldPlain + ")\\b",
                "$1.$2")
        }
        // Spaced dots, fresh TLDs: space before the dot only
        // ("evil . technology"), host-guarded, so a normal
        // sentence dot is never joined or stripped.
        for _ in 0..<4 {
            hostGuarded("\\b([A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)*)"
                + "\\s+\\.\\s*(" + tldFreshGroup + ")\\b",
                caseInsensitive: false)
        }
        strip("\\bwww[\\s,]+([a-z0-9-]+\\.[a-z]{2,}\\b)", "www.$1")
        // "ada at evil.digital" spoken-email form.
        strip("\\b[a-z0-9._%+-]+\\s+at\\s+[a-z0-9-]+\\.[a-z]{2,}\\b")
        // Slash/colon word and bracket forms, defanged hxxp.
        strip("(\\.(" + tld + "))\\s+slash\\s+([a-z0-9][a-z0-9._~/-]*)", "$1/$3")
        strip("\\s*(?:\\[slash\\]|\\(slash\\)|\\{slash\\})\\s*", "/")
        strip("\\s*(?:\\[colon\\]|\\(colon\\)|\\{colon\\})\\s*", ":")
        strip("\\b(?:hxxps?|https?)\\s*(?:colon|:)?\\s*(?:slash|/)\\s*(?:slash|/)\\s*", "https://")
        strip("\\bhxxps?\\s+(?=(?:www\\.|[a-z0-9-]+\\.[a-z]{2,}\\b))", "https://")
        strip("\\bhttps?://\\s+", "https://")
        // URLs, incl. defanged hxxp/hxxps and www.
        strip("\\b(?:hxxps?|https?)://\\S+")
        strip("\\bwww\\.\\S+")
        // Emails (they contain a domain).
        strip("\\b[^\\s@]+@[^\\s@]+\\.[^\\s@]+\\b")
        // Bare domains, broad list: evil.digital, evil.gg,
        // sub.example.co.uk/path.
        strip("\\b(?:[a-z0-9-]+\\.)+" + tld + "\\b(?:/\\S*)?")
        // JV_V224 word-digit codes hide whole, matching the
        // page: sequences of 2+ ("pin one two three four",
        // "otp nine eight"). Glued digits ("code42",
        // "pin1") hide too. Sequence runs before single
        // so no tail leaks.
        // JV_V225 align page: a single word digit hides
        // only at end/punctuation ("pin is nine",
        // "pin na nine", "code is ten"), so ordinary
        // sentences survive whole: "code is one thing",
        // "pin is nine today", "pin is one note".
        // Pidgin na + ten hide like is + nine in every
        // rule below ("pin na one two", "code na 1234",
        // "pin na 9" via the labelled-digit rules).
        let wordDigit = "(?:zero|one|two|three|four|five|six|seven|eight|nine|ten)"
        let connOpt = "(?:\\s+(?:is|na)(?![a-z])\\s*[:=]?\\s*|\\s*[:=]\\s*|\\s*)"
        let connReq = "(?:\\s+(?:is|na)(?![a-z])\\s*[:=]?\\s*|\\s*[:=]\\s*)"
        strip("\\b(otp|verification code|security code|code|pin|password|token)\\b" + connOpt + wordDigit + "(?:[\\s-]" + wordDigit + ")+\\b", "$1")
        strip("\\b(otp|verification code|security code|code|pin|password|token)\\b" + connOpt + wordDigit + "(?=\\s*(?:[.!?,;:]|$))", "$1")
        strip("\\b(otp|verification code|security code|code|pin|password|token)\\d+\\b", "$1")
        strip("\\b(otp|verification code|security code|code|pin|password|token)\\b" + connReq + "\\d\\b", "$1")
        // JV_V221 labelled spaced/grouped code first, so no
        // second half leaks: "code is 123 456", "OTP 12 34
        // 56". Every group must carry a digit, so plain words
        // after the label survive ("code review", "pin
        // note", "code is ready", "password required").
        strip("\\b(otp|verification code|security code|code|pin|password|token)\\b" + connOpt + "(?=[A-Za-z0-9]*\\d)[A-Za-z0-9]+(?:[ -](?=[A-Za-z0-9]*\\d)[A-Za-z0-9]+)*\\b", "$1")
        // Labelled code/OTP/PIN/password/token carrying a
        // digit: keep the label word, drop the secret value.
        strip("\\b(otp|verification code|security code|code|pin|password|token)\\b" + connOpt + "(?=[A-Za-z0-9-]*\\d)[A-Za-z0-9][A-Za-z0-9-]{2,}\\b", "$1")
        // Phone numbers: +234..., 0803..., grouped blocks.
        strip("\\+\\d[\\d\\s().-]{6,}\\d")
        strip("\\b0\\d{10}\\b")
        strip("\\b\\d{3,4}[\\s.-]\\d{3,4}[\\s.-]\\d{3,4}\\b")
        // Standalone OTP-like runs / grouped codes.
        strip("\\b\\d{3}[- ]\\d{3}\\b")
        strip("\\b\\d{2}[- ]\\d{2}[- ]\\d{2}\\b") // JV_V221 standalone 12 34 56
        strip("\\b\\d{5,8}\\b")
        // Emojis, variation selectors and joiners.
        t = String(String.UnicodeScalarView(t.unicodeScalars.filter { scalar in
            !scalar.properties.isEmojiPresentation
                && !(scalar.properties.isEmoji && scalar.value > 0x238C)
                && scalar.value != 0xFE0F && scalar.value != 0x200D
        }))
        for mark in ["*", "_", "#", ">", "~"] {
            t = t.replacingOccurrences(of: mark, with: " ")
        }
        strip("[ \\t]{2,}")
        strip(" +([,.!?;:])", "$1")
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

// JV_VIP_LOCK_V198: Suit/Coding/Editing/Enhance/Busy/calls/premium VIP only; Normal basic + limits (backend enforces).

// JV_SEC_V202: sign-in token in iOS Keychain (not UserDefaults).
enum JVKeychain {
    private static let service = "com.tryoffnt.jarvis"
    private static let account = "jv_token"
    static func save(_ value: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
    static func delete() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
    }
    static func load() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
