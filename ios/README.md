# Jarvis iOS — free GitHub build, honest install limits

## What GitHub can do free
GitHub Actions macOS runners compile a real iOS app with Xcode.
Public repo = free macOS minutes. This folder builds an **unsigned**
`Jarvis-unsigned.ipa` (native SwiftUI shell + WKWebView loading the live
Jarvis `/app`, sign-in kept, mic/camera permission strings included).
No Mac, no $99/yr Apple Developer account, no card.

## What GitHub cannot do
GitHub cannot sign the IPA for other people's iPhones. Apple only lets
an app install if it is signed for that device. Without the paid
developer account, each iPhone owner signs it themselves with a
**free Apple ID** using SideStore / AltStore / Sideloadly.

Honest free-Apple-ID limits (Apple's rules, same for every tool):
- App stops opening after **7 days** unless refreshed (SideStore refreshes
  on the iPhone itself; AltStore needs the computer on same Wi-Fi;
  Sideloadly needs the computer + cable again). Refresh keeps data.
- Max **3 sideloaded apps** active at once (SideStore/AltStore counts as 1).
- One-time setup needs a **computer once** (Windows/Mac/Linux) for
  SideStore/AltStore pairing. No computer at all = use the Safari PWA.
- Developer Mode must be ON (Settings → Privacy & Security → Developer
  Mode, iOS 16+), and trust the Apple ID in Settings → General →
  VPN & Device Management.
- No App Store, no TestFlight, no push notifications / background wake
  word / floating orb like Android. It is a real installed app icon,
  not a browser shortcut, but the Jarvis face inside is the web app.

## Install steps for an iPhone friend
1. One-time: set up SideStore (docs.sidestore.io) with a computer once,
   sign in with free Apple ID. Or AltStore/Sideloadly if a computer is
   always nearby.
2. Download `Jarvis-unsigned.ipa` from the GitHub Actions artifact
   (or release, once published there).
3. SideStore → My Apps → + → pick the IPA. It signs + installs.
4. Settings → Privacy & Security → Developer Mode ON → restart.
   Settings → General → VPN & Device Management → Trust.
5. Every few days open SideStore → Refresh All (before 7 days pass).

## Where to put this
Copy this folder as `ios/` plus `.github/workflows/build-ios-ipa.yml`
into the **public** `Jarvis.apk` repo (free macOS minutes), then
Actions → Build Jarvis iOS IPA → Run workflow → download artifact.
Do not put Apple ID passwords in GitHub secrets for signing — signing
happens on each person's own iPhone/computer, never in CI.

## VIP (creator + friends)

VIP is server-side on the same backend as Android: creator Google account gets VIP free forever automatically; close friends redeem a free one-use code in Tools > Private & safe > VIP code inside the iPhone app/PWA, same as Android. No Apple payment needed for creator/friend-code VIP.
