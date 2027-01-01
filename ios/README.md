# Jarvis iOS Normal — real native iPhone app (3.3.17, build338)

This is a **real native Swift/SwiftUI app**, not a web page in a shell.
Bright blue orb (purple waking/listening, red while thinking; tap orb to change style, remembered), native chat bubbles, composer at
the bottom, brain choice (Gemini / ChatGPT / Groq / Jarvis Auto), Live
voice (British Jarvis voice + mic dictation, mic stops after 5 seconds of silence, speech resets the timer, no loop, say ignore to stop), Tools (Editing, Enhancer, Learning chalkboard, Calculator
board, XO game, Suit, Coding, Busy, Jarvis Call, Morning Brief, Email, WhatsApp Bot, Reminder), Muse-style Settings with search and a usage
plan card. Chat talks to the Jarvis backend
`https://jarvis-brain-wn4n.onrender.com` (`/chat`).
Sign-in order: phone number + password first; Continue with Google is kept below that where Google exists. Google sign-in is not available in this iPhone build yet (cannot be faked), so use number + password here (Continue with Google is on the web/Android first screen). No SMS code for normal sign-in — an SMS code is only for trouble signing in / forgot password, and only if SMS is set up (NigeriaSMS free 100; if the free SMS codes have finished, Jarvis says so honestly). Register-first: the app calls `/auth/phone/register` first; only a 409 `account_exists` falls back to `/auth/phone/login` with the same password. The device token is stored in the iOS Keychain, so this iPhone is a trusted device: reopening needs no password until logout, account deletion or server revoke (checked via `/auth/device/resume` on open; offline keeps the token). Logout and delete-account in Settings > Profile clear the Keychain token. Nickname is optional later (Settings > Profile), never a first-screen loop. Needs iOS 16 or newer.

## Forgot / change password (iOS parity; labels build338)

Same code in the Normal and private VIP trees. Local only, not
pushed, no IPA built or claimed for this fix, and not tested on a
real iPhone yet.

- **Trouble signing in? / Forgot password** (sign-in screen) calls
  `POST /auth/phone/forgot` with the phone number. Only when the
  server says SMS is configured **and** `can_reset` does the app
  show the SMS reset code + new password step; that step calls
  `POST /auth/phone/verify` with `purpose: "reset"` and
  `new_password` (8 to 128 characters). Success signs this iPhone
  in as a trusted device and the server revokes other devices.
  The forgot answer never reveals whether the number has an
  account ("If this number has a Jarvis account, a reset code was
  sent by SMS"). A wrong/expired code, weak new password or
  network failure shows the honest server/network words and the
  password is not reset.
- **No SMS = no fake reset.** If SMS is not set up on the server,
  Forgot password
  honestly says Jarvis cannot send a reset code and cannot reset
  the password for you, and no code step appears. If you are
  still signed in on a trusted device, change the password in
  Settings there; otherwise contact the creator, TRY-OFF-NT.
  If SMS is configured on the server later, the same build shows
  the code step without an app update.
- **Change password** (Settings > Profile, signed in) takes the
  current password + a new password (8 to 128 characters) and
  calls `POST /auth/phone/change-password` with the trusted-device
  token. This iPhone **stays signed in** (its Keychain token is
  untouched, reopening still needs no password); the server
  revokes other devices, which then need the new password. Wrong
  current password, weak new password, no phone password on the
  account, or a network failure shows honest words and the
  password is not changed - success is shown only when the
  server confirms it.

Normal edition: public, restrictions stay. VIP only: Suit, Coding,
Editing, Enhance, Busy, Jarvis Call, premium named voices, smart
games, ChatGPT/Groq brains, deep think, web search, Morning Brief,
email to many people, WhatsApp Bot. Butler
(British) voice is included in Normal and VIP. Daily bars in Settings reset
at midnight (no manual reset). A one-account VIP code unlocks VIP
inside the app; the server checks the account on every request -
the app sends no edition header and never stores VIP entitlement
on the phone (checked fresh from the server each launch).

## Signing guide (free Apple ID, 7-day refresh)

GitHub Actions (macOS) compiles the unsigned Normal IPA, `Jarvis-Normal-unsigned.ipa` (build338 after the next CI run; until then the current download link may serve a previous build — do not claim the linked file is build338 yet. Google sign-in is not available in this iPhone build yet (cannot be faked) — sign in with phone number + password first; Continue with Google is on web/Android).
Apple only installs apps signed for that iPhone, so each person signs
it themselves with a **free Apple ID** — no $99/yr account, no card:

1. One-time: set up SideStore (docs.sidestore.io) or AltStore with a
   computer once (Windows/Mac/Linux), sign in with your free Apple ID.
   Sideloadly also works with a computer + cable each time.
2. Download `Jarvis-Normal-unsigned.ipa` (Normal IPA; build338 after the next CI run, current link may serve a previous build) from the GitHub release / Actions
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

## build338 IPA status (honest)

The v267 source and CI workflow are prepared locally. No v267 IPA
is claimed yet: it exists only after the GitHub Actions macOS
workflow runs successfully and produces the artifact. Not pushed
in this step.

## Morning Brief (build338)

Morning Brief call is VIP (Butler voice included in Normal and VIP). On iPhone it is a
local notification for the next occurrence of your chosen morning
time (non-repeating, rescheduled when you open Jarvis / VIP is
confirmed, and never scheduled past VIP expiry, so it stops when
a redeemed code ends); tap it to open the in-app Morning Brief
call screen. If Jarvis is not opened again, only that one
next-morning notification fires. Apple does not allow boot/power-on
ringing, full-screen incoming calls, or PSTN phone-network calls.
Mic stops after 5 seconds of silence everywhere; recognised
speech resets the timer, so long speech is not hard-cut. No loop;
say "ignore" to stop. JV_MORNING_BRIEF_V204 JV_MIC_5S_V207

## Email (build338)

Tools > Email: preview/edit first, then the system mail sheet (or
mailto fallback) opens and YOU tap Send. Jarvis never sends
silently and never asks for an email password. Email to 1 person
is Normal; email to many people is VIP (50 recipients total
across To/CC/BCC, duplicates count once, CC/BCC are VIP-only and
are cleared if VIP expires). Butler/basic chat stay in Normal.
JV_MAIL_V204

## WhatsApp Bot (build338)

Tools/Settings > WhatsApp Bot (VIP only): status OFF / not
connected, bot not live until official Meta WhatsApp Cloud API
setup is finished. No pairing code, no unofficial QR login.
Connect steps summary inside; compose person/group is
preview-only with Send disabled honestly while OFF (final Send
tap is the user's only when connected). Groups: tagged only.
Busy Mode is joined to the bot. JV_WA_BOT_V204

## Plain truth about iPhone

Apple does not let any app like this replace Siri, read messages from
other apps, float over other apps, listen in the background for a wake
word, or send push notifications in this free-signed build. Jarvis
works fully inside its own app window, with local reminders.
It has **not been tested on a real iPhone yet**, and the IPA size is
unknown until the CI build runs.

> Honest parity note (v267, local testing; public Normal Android download
> is still v186): spoken Gmail/other-app notifications and the
> selected-apps picker are Android native features. On iPhone, Apple
> does not let Jarvis read Gmail or other apps' notifications. PC
> web/PWA cannot read them either. VIP stays private — no public
> VIP download.

## Where to put this

Copy this folder as `ios/` plus `.github/workflows/build-ios-ipa.yml`
into the **public** `Jarvis.apk` repo (free macOS minutes), then
Actions -> Build Jarvis iOS Normal IPA -> Run workflow -> download the
artifact / release IPA.

## About the creator (also inside the app)

O.triumphant.k, Nigeria, +2349126634922, triumphantottah@gmail.com,
GitHub triumphant-TRY-OFF-NT, motto ALWAYS TRY,
https://try-off-nt-creations.onrender.com
Designed and created by ~TRY-ÕFF-NT~.

## Copyright

Copyright © 2026 **O.triumphant.k** (~TRY-ÕFF-NT~ / TRY-OFF-NT). All rights reserved.

Jarvis is designed and created by TRY-OFF-NT. Please do not copy, rebrand, redistribute, or sell the source, artwork, text, or downloads without prior written permission. The official Normal release may be downloaded for personal use from [TRY-OFF-NT Creations](https://try-off-nt-creations.onrender.com).

See [`LICENSE`](../LICENSE) and [`NOTICE`](../NOTICE). Third-party materials remain under their own licences.

build338: Normal app redeems one-account VIP codes in Settings > Your plan (backend POST /vip/redeem) and refreshes account VIP via GET /vip/status on launch/sign-in/Settings. VIP entitlement is in-memory only (never UserDefaults), no X-Jarvis-Edition header is sent, sign-in token lives in the iOS Keychain. Same code in the private VIP tree. Local only, not pushed, no IPA built or claimed.

build342 Normal source (2027-01-01): orb/Send/Tools/feature interfaces update, same as Android Normal v346. IPA/real iPhone unverified.
