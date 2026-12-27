# Jarvis iOS FREE — real native iPhone app (3.3.17, build 186)

This is a **real native Swift/SwiftUI app**, not a web page in a shell.
Bright blue orb (red while thinking), native chat bubbles, composer at
the bottom, brain choice (Gemini / ChatGPT / Groq / Jarvis Auto), Live
voice (British Jarvis voice + mic dictation, mic off after 3 seconds of
silence), Tools (Editing, Enhancer, Learning chalkboard, Calculator
board, XO game, Reminder), Muse-style Settings with search and a usage
plan card. Chat talks to the Jarvis backend
`https://jarvis-brain-wn4n.onrender.com` (`/onboard`, `/chat`).
Sign-in is Gmail-name boom: type your name once, no password, Jarvis
remembers it on the iPhone. Needs iOS 16 or newer.

FREE edition: public, daily restrictions stay (time / enhance 3 /
create 3 / video 1 bars in Settings, reset daily). A VIP code still
unlocks VIP inside the app.

## Signing guide (free Apple ID, 7-day refresh)

GitHub Actions (macOS) compiles an **unsigned** `Jarvis-unsigned.ipa`.
Apple only installs apps signed for that iPhone, so each person signs
it themselves with a **free Apple ID** — no $99/yr account, no card:

1. One-time: set up SideStore (docs.sidestore.io) or AltStore with a
   computer once (Windows/Mac/Linux), sign in with your free Apple ID.
   Sideloadly also works with a computer + cable each time.
2. Download `Jarvis-unsigned.ipa` from the GitHub release / Actions
   artifact.
3. SideStore -> My Apps -> + -> pick the IPA. It signs and installs.
4. iPhone Settings -> Privacy & Security -> Developer Mode ON ->
   restart. Settings -> General -> VPN & Device Management -> Trust
   your Apple ID.
5. **Every 7 days**: open SideStore -> Refresh All before the 7 days
   pass (AltStore: same Wi-Fi as the computer). Refresh keeps your
   data. If it expires, refresh and it opens again.
6. Max 3 sideloaded apps at once on a free Apple ID (SideStore counts
   as 1). No computer at all = use the Safari PWA instead.

Never put Apple ID passwords in GitHub secrets: signing happens on
each person's own iPhone/computer, never in CI.

## Plain truth about iPhone

Apple does not let any app like this replace Siri, read messages from
other apps, float over other apps, listen in the background for a wake
word, or send push notifications in this free-signed build. Jarvis
works fully inside its own app window, with local reminders.
It has **not been tested on a real iPhone yet**, and the IPA size is
unknown until the CI build runs.

## Where to put this

Copy this folder as `ios/` plus `.github/workflows/build-ios-ipa.yml`
into the **public** `Jarvis.apk` repo (free macOS minutes), then
Actions -> Build Jarvis iOS FREE IPA -> Run workflow -> download the
artifact / release IPA.

## About the creator (also inside the app)

O.triumphant.k, Nigeria, +2349126634922, triumphantottah@gmail.com,
GitHub triumphant-TRY-OFF-NT, motto ALWAYS TRY,
https://try-off-nt-creations.onrender.com
Designed and created by ~TRY-ÕFF-NT~.
