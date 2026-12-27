import SwiftUI
import WebKit
import UIKit

@main
struct JarvisApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    var body: some View {
        JarvisWebView()
            .ignoresSafeArea(edges: .bottom)
            .background(Color.black)
    }
}

struct JarvisWebView: UIViewRepresentable {
    // JV_MORE_FEATURES_V165 JV_GLOW_STRENGTH_V165 JV_HELMET_BLUE_V164 JV_HELMET_SMALL_V163 JV_BIG_FEATURE_V166 JV_SETTINGS_PRESS_V166 JV_EMOJI_MOOD_V166 JV_UI_ENGLISH_V166 JV_SETTINGS_VIDEO_V167 JV_SETTINGS_SEARCH_CLAP_LIVE_MOOD_V168 JV_VIDEO_GLITCH_V169 JV_BROWSER_FAULTS_V170 JV_REPO_BIG_V170 JV_SPOKEN_AUTO_V171 JV_PIDGIN_FIX_V172 JV_ENHANCER_SHARP_V173 JV_ENHANCER_FIX_V174 JV_ENHANCER_100_V175 JV_BRAINS_SHOW_V176 JV_FAULTS_V177 JV_BRIGHT_BOARD_V178 JV_MISSED_CALL_V179 JV_FINAL_V180 JV_MIC_LOOP_V181 JV_CREDIT_V181 JV_SIMPLE_V182 JV_CREDIT_V182 JV_POLISH_V183 JV_SETTINGS_V184 JV_USAGE_V184 JV_BUSY_V185: same Life OS + Settings press + Mood and emojis + English UI page as Android + green motherboard AppIcon; final polish, clean face no overlay card, shared Jarvis page (same page as Android); build183 cache-bust so iPhone does not stay old.
    // Same live Jarvis the PWA uses, so chat/brains/updates stay in sync.
    private let startURL = URL(string: "https://jarvis-brain-wn4n.onrender.com/app?build=185")!

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default() // keep sign-in between launches
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.bounces = false
        webView.backgroundColor = .black
        webView.isOpaque = false
        webView.load(URLRequest(url: startURL))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        // Open target=_blank / external links in the same web view.
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        // JV_IPHONE_PARITY: mailto:/tel:/sms:/WhatsApp/TikTok and other
        // external links must open the real iPhone app, not trap inside
        // the web view. Jarvis's own host stays inside.
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow); return
            }
            let scheme = (url.scheme ?? "").lowercased()
            if scheme != "http" && scheme != "https" && scheme != "about" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel); return
            }
            if let host = url.host, host != "jarvis-brain-wn4n.onrender.com",
               navigationAction.navigationType == .linkActivated {
                UIApplication.shared.open(url)
                decisionHandler(.cancel); return
            }
            decisionHandler(.allow)
        }

        // Grant mic/camera to Jarvis's own page when iOS has already
        // approved the app-level permission (Info.plist usage strings).
        @available(iOS 15.0, *)
        func webView(_ webView: WKWebView,
                     requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo,
                     type: WKMediaCaptureType,
                     decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(origin.host == "jarvis-brain-wn4n.onrender.com" ? .grant : .deny)
        }
    }
}
