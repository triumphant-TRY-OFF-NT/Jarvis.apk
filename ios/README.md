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


## Jarvis on iPhone, simple (version 3.3.17, build 185)
FREE and VIP look and work the same. Open the app and you see one
simple Jarvis screen: sign in once, then type or tap the mic and
talk. Everything advanced stays hidden inside the app's own menus
until you open them. Nothing extra is put on the first screen.

New in build 185: final polish on the shared Jarvis page —
clean face, no overlay card, bright orb, easy brain choice,
clean writing inside its box. Same page Android uses, so
iPhone and Android stay the same.

The mic opens once when Jarvis asks you something. If you say
nothing for 3 seconds it goes away by itself. It does not keep
coming back on its own, and it stays only while you are speaking.

About the creator, inside the app: O.triumphant.k, Nigeria, phone
+2349126634922, website https://try-off-nt-creations.onrender.com
(tap it, or copy it as plain text).

Turn things on in the iPhone Settings app:
- Notifications: Settings -> Notifications -> Jarvis -> Allow
  Notifications ON.
- Mic and camera: Settings -> Privacy & Security -> Microphone /
  Camera -> Jarvis ON.

Plain truth about iPhone: Apple does not let any app like this
replace Siri, read messages from other apps, float over other
apps, listen in the background for a wake word, or send push
notifications in this free-signed build. Jarvis works inside its
own app window. The app icon is the green board with the black AI
chip. Each person signs the app with their own free Apple ID and
refreshes it before 7 days pass (steps above). It has not been
tested on a real iPhone yet. This build shows the new page only
after the Jarvis server update is pushed; until then the app
still shows the older live page.
