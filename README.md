# Jarvis PC Normal (Windows)

Public Normal Windows portable build of Jarvis, designed and created by TRY-OFF-NT. The Electron shell source is in [`pc/`](pc/); GitHub Actions builds the portable `.exe` from it (`.github/workflows/build-windows-pc.yml`).

Official downloads: https://try-off-nt-creations.onrender.com

Windows note: the portable `.exe` is unsigned, so Windows SmartScreen may
show "More info → Run anyway" on first open. The PC build needs internet
for chat (the backend may take up to a minute to wake). Normal limits apply;
VIP is a separate private edition/code — never download VIP files from
unofficial links. Sign in inside Jarvis with your phone number +
password first (Google optional later; SMS code only if configured,
no permanent free SMS). Paid VIP turns on with a one-account code
redeemed inside the Normal app; the private VIP file is only for
the creator and close friends.

build266 (local testing, not pushed): mic stops after 5 seconds of
silence (speech resets the timer, not a hard cut), no loop, say
ignore to stop. Morning Brief call is VIP: the Normal PC shell
shows the Morning Brief notification only with a
server-confirmed redeemed VIP code (GET /vip/status, fail
closed), re-checked every 5 minutes inside the same-day
catch-up window (chosen time to 21:00), so a sleeping server
or later sign-in can still catch up that day; the VIP edition
notifies at the chosen tray time (tray/orb menu "Morning Brief
time (VIP / redeemed code)", default 07:00, saved on this PC)
while Jarvis PC/tray is running with NO server expiry/code
check — the local VIP file is unlimited, so an expired server
code does not block it. An explicit page Morning Brief
time/off overrides the tray time. Single-fire: shell
notification and page scheduler coordinate via page markers,
so only one alerts per day; clicking the notification after
the page already rang opens the existing call or says so
honestly, never a second ring. Click otherwise opens the
in-app call screen. Tray/orb items
are marked "Morning Brief call (VIP)". No boot/power-on ring if
the app is not running, no full-screen incoming call, no PSTN
phone-network call. Public Normal Android stays v186. Exe not
rebuilt/verified on Dell for v266.

> Honest parity note (v266, local testing; public Normal Android download
> is still v186): spoken Gmail/other-app notifications and the
> selected-apps picker are Android native features. On iPhone, Apple
> does not let Jarvis read Gmail or other apps' notifications. PC
> web/PWA cannot read them either. VIP stays private — no public
> VIP download.

Email (build266, JV_MAIL_V207): email to 1 person is Normal; email to many people is VIP (max 50 recipients total, duplicates count once; Butler/basic chat included in Normal). User taps Send, no silent send, no email password. The shell opens mailto:/Gmail-compose links externally from plain page navigation only (will-navigate/window-open/frame; the old preload __JV_MAIL__ helper was removed as dead code — the page never called it), counting recipients in the main process every time: VIP edition = 50; Normal edition = 1 unless the server confirms a redeemed VIP code for the signed-in account (GET /vip/status), then 50 until that VIP expires. If the server cannot be reached, Normal many-people email stays blocked with an honest message (fail closed). Not yet verified on the Dell.

## Copyright

Copyright © 2026 **O.triumphant.k** (~TRY-ÕFF-NT~ / TRY-OFF-NT). All rights reserved.

Jarvis is designed and created by TRY-OFF-NT. Please do not copy, rebrand, redistribute, or sell the source, artwork, text, or downloads without prior written permission. The official Normal release may be downloaded for personal use from [TRY-OFF-NT Creations](https://try-off-nt-creations.onrender.com).

See [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE). Third-party materials remain under their own licences.

WhatsApp Bot (build266, JV_WA_BOT_V207): tray/orb menu "WhatsApp Bot (VIP, OFF - not connected)" opens Jarvis, where the page owns the WhatsApp Bot spot (the old preload __JV_WHATSAPP_BOT__ helper was removed as dead code; likewise __JV_MIC_WINDOW_SECONDS — the page enforces the 5s-of-silence mic rule itself). Not a live bot: VIP only, bot not live until official Meta WhatsApp Cloud API setup, no pairing code, group tagged only, Busy joined, compose Send disabled honestly while OFF (final Send tap user only when connected).

build342 Normal source (2027-01-01): loads live /app v346. exe/Dell unverified.
