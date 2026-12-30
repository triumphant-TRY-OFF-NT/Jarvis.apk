/* build285. */
/* Normal edition: PC flag only, no VIP. */
const { contextBridge } = require("electron");
/* Expose edition/PC flags ONLY on the trusted Jarvis page itself —
   never to sign-in popups, embedded frames or code previews.
   JV_V208: dead preload helpers removed. The page never read
   __JV_WHATSAPP_BOT__ (it owns the WhatsApp Bot spot, bot OFF
   until Meta setup) or __JV_MIC_WINDOW_SECONDS (the page enforces
   the 5s-of-silence mic rule itself), so both are gone. The old
   __JV_MAIL__ preload helper was also removed as dead code: the
   page never called it. Email works by plain mailto:/Gmail-
   compose navigation, which the main process intercepts and
   recipient-counts before opening externally (1 Normal, 50 VIP /
   server-confirmed redeemed code; user taps Send). */
(function () {
  try {
    const u = new URL(window.location.href);
    const ok = (u.protocol === "https:" &&
                u.hostname === "jarvis-brain-wn4n.onrender.com") ||
               (u.protocol === "file:" &&
                /(shell|jarvis)\.html$/.test(u.pathname));
    if (!ok) return;
  } catch (e) { return; }
  contextBridge.exposeInMainWorld("__JV_PC", true);
})();
