/* Jarvis for PC (Windows) — own code, Electron shell.
   OFFLINE: interface bundled in app/jarvis.html (desktop layout),
   floating orb window, global shortcuts. Normal edition: no VIP flag. */
const { app, BrowserWindow, Tray, Menu, globalShortcut, ipcMain, Notification,
        shell, nativeImage, screen, desktopCapturer, session } = require("electron");
const path = require("path");
const fs = require("fs");
const { pathToFileURL } = require("url");
const APP_DIR_URL = pathToFileURL(__dirname).href;
const BUILD = 285; /* build285 */

app.disableHardwareAcceleration(); /* old Dell/Intel GPU crash fix */
app.commandLine.appendSwitch("disable-gpu");
app.commandLine.appendSwitch("disable-software-rasterizer");
/* Renderer sandbox stays ON (sandbox:true below). */
/* OFFLINE interface: bundled inside the .exe, opens with no internet.
   Chat/API still reach the live backend when internet dey. */
const APP_FILE = path.join(__dirname, "shell.html"); /* instant shell: interface shows immediately, jarvis.html loads in frame behind it (1MB head script blocked first paint = blank on old Dell) */
const BACKEND = "https://jarvis-brain-wn4n.onrender.com";
let mainWin = null;
let orbWin = null;
let tray = null;
let quitting = false;
/* JV_MORNING_BRIEF_V207 PC honest limits: Morning Brief call is VIP.
   JV_V220: Windows notification at the chosen time (default 07:00
   local) while Jarvis PC/tray is running, with same-day catch-up:
   starting/waking after the chosen time still notifies once that
   day, up to 21:00, never twice (last day saved in userData).
   Click opens the in-app Morning Brief call screen; if that hook
   is missing Jarvis says so honestly, never opens Live instead.
   VIP edition: the local VIP file is unlimited, so no server
   redeemed code is required for this local notification (an
   expired server code does not block it). Normal edition: the
   shell notifies only when the server confirms a redeemed VIP
   code for the signed-in account (fail closed, re-checked every
   few minutes inside the catch-up window); the tray item opens
   Jarvis where the brief itself is server-gated (Butler included
   in Normal and VIP). An explicit Morning Brief OFF (page
   setting jv204_morning, or enabled:false in morning-brief.json)
   is respected; an explicit page time wins over the tray time.
   JV_V221 single-fire: shell notification and the page
   scheduler coordinate through page localStorage markers
   (jv204_morning_done_<date> set by whichever fires first,
   plus jv_pc_morning_notified_<date> for a shell claim), so
   only one of them alerts per day; clicking the notification
   after the page already rang opens the existing call or
   says so honestly, never a second testMorning ring.
   No boot/power-on ring if the app is not running, no
   full-screen incoming call, no PSTN call. */
let refreshTrayMenu = () => {};
let lastMorningBriefDay = "";
/* JV_MORNING_BRIEF_V207 + JV_V208 + JV_V220: Morning Brief call
   is VIP. Checked BEFORE any notification is shown: VIP edition
   notifies from its local unlimited file (no server code check);
   Normal edition notifies only with a server-confirmed redeemed
   VIP code (refreshServerVip), re-checked inside the catch-up
   window so a sleeping server/sign-in later that morning can
   still catch up. Chosen time: tray/orb menu "Morning Brief
   time (VIP)" presets saved in userData, default 07:00; an
   explicit page Morning Brief time/off overrides it. */
const IS_VIP_EDITION = false;
const MORNING_TIMES = ["05:00","06:00","06:30","07:00","07:30","08:00","09:00"];
let morningBriefTime = "07:00";
let morningBriefEnabled = true; /* explicit off in settings file */
let morningServerRetryAt = 0; /* Normal: throttle server re-checks */
const morningStartAt = Date.now();
function morningSettingsFile() {
  try { return path.join(app.getPath("userData"), "morning-brief.json"); }
  catch (e) { return null; }
}
function saveMorningSettings() {
  try {
    const f = morningSettingsFile();
    if (f) fs.writeFileSync(f, JSON.stringify({
      time: morningBriefTime, enabled: morningBriefEnabled,
      lastDay: lastMorningBriefDay }));
  } catch (e) { /* choice still applies this run */ }
}
function loadMorningBriefTime() {
  try {
    const f = morningSettingsFile();
    if (f && fs.existsSync(f)) {
      const s = JSON.parse(fs.readFileSync(f, "utf8")) || {};
      if (MORNING_TIMES.indexOf(s.time) !== -1) {
        morningBriefTime = s.time;
      }
      if (s.enabled === false || s.on === false || s.off === true) {
        morningBriefEnabled = false; /* explicit off respected */
      } else if (s.enabled === true || s.on === true) {
        morningBriefEnabled = true;
      }
      if (typeof s.lastDay === "string" && s.lastDay) {
        lastMorningBriefDay = s.lastDay; /* no duplicate on restart */
      }
    }
  } catch (e) { /* default 07:00, on */ }
}
function setMorningBriefTime(t) {
  if (MORNING_TIMES.indexOf(t) === -1) return;
  morningBriefTime = t;
  /* JV_V221: keep lastMorningBriefDay (persisted). Changing the
     time after today's brief already notified must NOT cause a
     second notification today; tomorrow still works. If today
     has not notified yet and the new time is already due, the
     normal tick catch-up (chosen time..21:00, once/day) fires. */
  saveMorningSettings(); /* keeps explicit off + saved last day */
  refreshTrayMenu();
}
/* JV_V220 pure due/allow rules (unit-tested): due from the chosen
   time until 21:00 the same day (a chosen time after 21:00 is
   honoured as chosen), once per day, never when explicitly off. */
function morningDueAt(now, chosen, lastDay, enabled) {
  if (!enabled || lastDay === now.toDateString()) return false;
  const m = /^(\d{1,2}):(\d{2})$/.exec(String(chosen || ""));
  if (!m) return false;
  const start = Number(m[1]) * 60 + Number(m[2]);
  const mins = now.getHours() * 60 + now.getMinutes();
  if (mins < start) return false;
  return mins <= 21 * 60 || start > 21 * 60;
}
function morningAllow(isVipEdition, st) {
  /* VIP edition local file is unlimited: an expired/absent server
     redeemed code must not block the local notification. Normal
     edition is unchanged: server-confirmed redeemed code only. */
  if (isVipEdition) return true;
  return !!(st && st.vip);
}
let morningMarkersPendingDay = ""; /* JV_V221 claim retry */
/* JV_V221 single-fire markers, shared with the page scheduler
   through its localStorage (same origin/frame the prefs are
   read from): the page sets jv204_morning_done_<date> before
   it rings; the shell claim sets that same done marker plus
   jv_pc_morning_notified_<date> before it notifies, atomically
   inside one page script, so the scheduler (2.5s tick) cannot
   ring in between. Whichever fires first wins the day. */
function morningDayKey(now) {
  const p = (n) => String(n).padStart(2, "0");
  return now.getFullYear() + "-" + p(now.getMonth() + 1) +
         "-" + p(now.getDate());
}
function morningPageScript(action, dayKey) {
  /* action/dayKey are internal constants, never page input. */
  return "(function(){try{var w=window;try{var f=" +
    "document.getElementById('frame');if(f&&f.contentWindow)" +
    "w=f.contentWindow;}catch(e){}" +
    "try{if(!w.location||/about:blank/.test(w.location.href))" +
    "return null;}catch(e){return null;}" +
    "var ls=w.localStorage;if(!ls)return null;" +
    "var doneKey='jv204_morning_done_" + dayKey + "';" +
    "var notifiedKey='jv_pc_morning_notified_" + dayKey + "';" +
    "var done=ls.getItem(doneKey)==='1';" +
    "var notified=ls.getItem(notifiedKey)==='1';" +
    "var callOpen=false;try{callOpen=!!(w.document&&" +
    "w.document.getElementById('jv204-call'));}catch(e){}" +
    "var action='" + action + "';" +
    "if(action==='claim-notify'){" +
    "if(done||callOpen)return{claimed:false,done:done," +
    "notified:notified,callOpen:callOpen};" +
    "ls.setItem(notifiedKey,'1');ls.setItem(doneKey,'1');" +
    "return{claimed:true,done:true,notified:true," +
    "callOpen:false};}" +
    "if(action==='claim-open'){" +
    "if(callOpen)return{decision:'existing'};" +
    "if(notified){ls.removeItem(notifiedKey);" +
    "ls.setItem(doneKey,'1');return{decision:'open'};}" +
    "if(done)return{decision:'done'};" +
    "ls.setItem(doneKey,'1');return{decision:'open'};}" +
    "if(action==='consume-notified'){" +
    "if(notified)ls.removeItem(notifiedKey);" +
    "return{done:done,notified:false,callOpen:callOpen};}" +
    "var raw=ls.getItem('jv204_morning');" +
    "if(!raw)return{found:false,doneToday:done," +
    "notifiedToday:notified,callOpen:callOpen};" +
    "var p=JSON.parse(raw);" +
    "return{found:true,explicit:!!p.explicit," +
    "on:p.explicit?!!p.on:true,hour:p.hour,minute:p.minute," +
    "doneToday:done,notifiedToday:notified,callOpen:callOpen};" +
    "}catch(e){return null;}})()";
}
async function pageMorningRun(action) {
  if (!mainWin) return null;
  try {
    const r = await mainWin.webContents.executeJavaScript(
      morningPageScript(action, morningDayKey(new Date())));
    return (r && typeof r === "object") ? r : null;
  } catch (e) { return null; }
}
/* Explicit page Morning Brief prefs (jv204_morning) plus the
   single-fire markers, if readable. Null = page not ready. */
async function pageMorningPrefs() {
  return pageMorningRun("state");
}
function morningNote(text) {
  /* JV_V221 honest in-page note (already-rang today), with a
     plain notification fallback if the page cannot show it. */
  const fallback = () => {
    try {
      if (Notification.isSupported()) {
        new Notification({ title: "Jarvis Morning Brief",
          body: text }).show();
      }
    } catch (e) { /* best-effort */ }
  };
  if (!mainWin) { fallback(); return; }
  mainWin.webContents.executeJavaScript(
    "(function(){var w=window;try{var f=" +
    "document.getElementById('frame');if(f&&f.contentWindow)" +
    "w=f.contentWindow;}catch(e){}try{var d=w.document;var el=" +
    "d.getElementById('jv-morning-unavailable');" +
    "if(!el){el=d.createElement('div');" +
    "el.id='jv-morning-unavailable';" +
    "el.setAttribute('role','alert');" +
    "el.style.cssText='position:fixed;left:16px;right:16px;" +
    "bottom:96px;z-index:2147483647;background:#132238;" +
    "color:#fff;border:1px solid #38bdf8;border-radius:14px;" +
    "padding:14px 16px;font-family:system-ui,sans-serif;" +
    "font-size:15px;line-height:1.45';d.body.appendChild(el);}" +
    "el.textContent=" + JSON.stringify(text) + ";" +
    "setTimeout(function(){try{el.remove()}catch(e){}},8000);" +
    "return 'shown';}catch(e){return false;}})()"
  ).then((r) => { if (r !== "shown") fallback(); })
   .catch(fallback);
}
function morningTimeMenuItem() {
  return { label: (IS_VIP_EDITION
      ? "Morning Brief time (VIP): "
      : "Morning Brief time (VIP / redeemed code): ")
      + morningBriefTime,
    submenu: MORNING_TIMES.map((t) => ({
      label: t, type: "radio", checked: t === morningBriefTime,
      click: () => setMorningBriefTime(t) })) };
}
function morningUnavailable() {
  try {
    if (Notification.isSupported()) {
      new Notification({ title: "Jarvis Morning Brief unavailable",
        body: "Morning Brief could not open inside Jarvis right " +
          "now. Open Jarvis, wait for it to load, then try " +
          "Morning Brief again." }).show();
    }
  } catch (e) { /* best-effort */ }
}
function openMorningBrief(fromNotification) {
  showMain(false);
  /* JV_V220: open the Morning Brief hook only. If it is missing
     (page still loading / older page), retry briefly while the
     page loads, then say so honestly in the page (or by
     notification). Never fall back to Live: wrong screen. */
  const attempt = (left) => {
    if (!mainWin) { morningUnavailable(); return; }
    const finalTry = left <= 0;
    mainWin.webContents.executeJavaScript(
      "(function(){var w=window;try{var f=" +
      "document.getElementById('frame');if(f&&f.contentWindow)" +
      "w=f.contentWindow;}catch(e){}try{if(w.__jv128Morning&&" +
      "typeof w.__jv128Morning.open==='function'){" +
      "w.__jv128Morning.open();return true;}}catch(e){}" +
      (finalTry
        ? "try{var d=w.document;var el=" +
          "d.getElementById('jv-morning-unavailable');" +
          "if(!el){el=d.createElement('div');" +
          "el.id='jv-morning-unavailable';" +
          "el.setAttribute('role','alert');" +
          "el.style.cssText='position:fixed;left:16px;right:16px;" +
          "bottom:96px;z-index:2147483647;background:#132238;" +
          "color:#fff;border:1px solid #38bdf8;border-radius:14px;" +
          "padding:14px 16px;font-family:system-ui,sans-serif;" +
          "font-size:15px;line-height:1.45';" +
          "d.body.appendChild(el);}" +
          "el.textContent='Morning Brief is unavailable right " +
          "now inside Jarvis. Please wait for Jarvis to finish " +
          "loading, then try Morning Brief again.';" +
          "setTimeout(function(){try{el.remove()}catch(e){}}," +
          "8000);return 'shown';}catch(e){return false;}"
        : "return false;") +
      "})()"
    ).then((r) => {
      if (r === true || r === "shown") return;
      if (!finalTry) setTimeout(() => attempt(left - 1), 1500);
      else morningUnavailable();
    }).catch(() => {
      if (!finalTry) setTimeout(() => attempt(left - 1), 1500);
      else morningUnavailable();
    });
  };
  if (!fromNotification) {
    /* Manual tray/orb open always opens. Consume any shell
       notified marker so clicking that notification later
       cannot ring a second time today. */
    pageMorningRun("consume-notified").catch(() => {});
    attempt(6);
    return;
  }
  /* JV_V221 notification click: claim the open in the page
     first. Call already open -> just show Jarvis. Page
     already rang today (done, no shell claim) -> honest
     note, never a second testMorning. Shell claim waiting
     (notified) or no marker -> open once. Page unreadable
     after retries -> honest unavailable, never blind-open. */
  const claimOpen = (left) => {
    pageMorningRun("claim-open").then((r) => {
      if (!r) {
        if (left > 0) setTimeout(() => claimOpen(left - 1), 1500);
        else morningUnavailable();
        return;
      }
      if (r.decision === "existing") { showMain(false); return; }
      if (r.decision === "done") {
        morningNote("Morning Brief already rang today inside " +
          "Jarvis, so I will not ring it again. Open Morning " +
          "Brief in Jarvis if you want to hear it again.");
        return;
      }
      attempt(6);
    }).catch(() => {
      if (left > 0) setTimeout(() => claimOpen(left - 1), 1500);
      else morningUnavailable();
    });
  };
  claimOpen(6);
}
let morningTickBusy = false;
async function morningBriefTick() {
  if (morningTickBusy) return;
  morningTickBusy = true;
  try {
    const now = new Date();
    const day = now.toDateString();
    if (morningMarkersPendingDay &&
        morningMarkersPendingDay !== day) {
      morningMarkersPendingDay = "";
    }
    if (morningMarkersPendingDay === day) {
      /* JV_V221 notified while the page was unreadable: keep
         trying to claim the markers so the page scheduler
         cannot ring second. If it already rang, claim-notify
         writes nothing and the click stays honest. */
      const r = await pageMorningRun("claim-notify");
      if (r) morningMarkersPendingDay = "";
      return;
    }
    if (lastMorningBriefDay === day) return; /* once per day */
    let enabled = morningBriefEnabled;
    let chosen = morningBriefTime;
    const prefs = await pageMorningPrefs();
    if (!prefs && Date.now() - morningStartAt < 120000) {
      return; /* page still loading: do not miss an explicit off */
    }
    if (prefs && prefs.found && prefs.explicit) {
      enabled = enabled && prefs.on !== false;
      const h = Number(prefs.hour), mi = Number(prefs.minute);
      if (isFinite(h) && isFinite(mi) && h >= 0 && h <= 23 &&
          mi >= 0 && mi <= 59) {
        chosen = String(h).padStart(2, "0") + ":" +
                 String(mi).padStart(2, "0");
      }
    }
    if (prefs && prefs.doneToday) {
      /* JV_V221 page scheduler already rang today (or an
         earlier shell claim did): never notify a second
         time, whatever the tray time says. */
      lastMorningBriefDay = day;
      saveMorningSettings();
      return;
    }
    /* JV_V220 catch-up: chosen time..21:00, once/day (above). */
    if (!morningDueAt(now, chosen, lastMorningBriefDay, enabled) ||
        !Notification.isSupported()) return;
    if (!IS_VIP_EDITION) {
      /* Normal: server-confirmed redeemed code only (unchanged).
         Re-check at most every 5 minutes inside the window, so a
         sleeping server or a later sign-in can still catch up
         without hammering the server every tick. */
      if (!mainWin || Date.now() < morningServerRetryAt) return;
      const st = await refreshServerVip();
      if (!morningAllow(false, st)) {
        morningServerRetryAt = Date.now() + 5 * 60 * 1000;
        return;
      }
    }
    /* VIP edition reaches here with no server check at all: the
       local VIP file is unlimited for this notification. */
    /* JV_V221 atomic claim in the page, immediately before
       notifying (after any server check): if the page
       scheduler rang while we were checking, do not notify.
       If the page is unreadable, notify and keep retrying
       the claim on later ticks (pending, above). */
    const claim = await pageMorningRun("claim-notify");
    if (claim && !claim.claimed) {
      lastMorningBriefDay = day;
      saveMorningSettings();
      return;
    }
    lastMorningBriefDay = day;
    saveMorningSettings(); /* restart today must not duplicate */
    if (!claim) morningMarkersPendingDay = day;
    const n = new Notification({ title: "Jarvis Morning Brief (VIP)",
      body: "Tap to open your Morning Brief call inside Jarvis." });
    n.on("click", () => openMorningBrief(true));
    n.show();
  } catch (e) { /* notification best-effort, never block launch */ }
  finally { morningTickBusy = false; }
}
loadMorningBriefTime();
setInterval(morningBriefTick, 30000);

/* External links: https only — never file:/custom schemes from page content.
   Trusted in-app hosts are matched by exact hostname, not substring. */
function openExternalHttps(url) {
  try {
    const u = new URL(url);
    if (u.protocol === "https:") shell.openExternal(u.href);
  } catch (e) { /* ignore malformed/blocked URLs */ }
}
function httpsHostIs(url, host) {
  try {
    const u = new URL(url);
    return u.protocol === "https:" && u.hostname === host;
  } catch (e) { return false; }
}

/* JV_V208 server VIP check (redeemed code / expiry) for the PC
   shell. The shell asks the backend itself (GET /vip/status with
   the signed-in page token, read only to make this one request,
   never stored or logged) instead of trusting a page flag a
   tampered page could forge. Cached 5 minutes; expiry is
   re-checked on every use. Unknown/offline = not confirmed VIP
   (fail closed for Normal many-people email and for the Normal
   Morning Brief reminder). https module, not fetch: the compat/
   offline Electron 22 main process has no global fetch. */
const https = require("https");
let serverVipCache = { at: 0, known: false, vip: false,
                       until: 0, forever: false };
function serverVipEffective(st) {
  const now = Math.floor(Date.now() / 1000);
  const vip = !!(st && st.known &&
    (st.forever || (st.until && st.until > now) ||
     (st.vip && !st.until)));
  return { known: !!(st && st.known), vip: vip,
           until: (st && st.until) || 0,
           forever: !!(st && st.forever) };
}
async function refreshServerVip() {
  if (Date.now() - serverVipCache.at < 5 * 60 * 1000 &&
      serverVipCache.known) {
    return serverVipEffective(serverVipCache);
  }
  try {
    if (!mainWin) return serverVipEffective(serverVipCache);
    const token = await mainWin.webContents.executeJavaScript(
      "(function(){try{var w=window;try{var f=document.getElementById('frame');" +
      "if(f&&f.contentWindow&&f.contentWindow.localStorage.getItem('jv_token'))" +
      "w=f.contentWindow;}catch(e){}return w.localStorage.getItem('jv_preview_token')" +
      "||w.localStorage.getItem('jv_token')||'';}catch(e){return '';}})()");
    if (!token || typeof token !== "string") {
      return serverVipEffective(serverVipCache);
    }
    const data = await new Promise((resolve) => {
      const req = https.request(
        "https://jarvis-brain-wn4n.onrender.com/vip/status",
        { method: "GET", timeout: 6000,
          headers: { "Authorization": "Bearer " + token } },
        (res) => {
          let body = "";
          res.on("data", (c) => { body += c; });
          res.on("end", () => {
            try {
              resolve(res.statusCode === 200
                ? JSON.parse(body) : null);
            } catch (e) { resolve(null); }
          });
        });
      req.on("timeout", () => { req.destroy(); resolve(null); });
      req.on("error", () => resolve(null));
      req.end();
    });
    if (data && typeof data === "object") {
      serverVipCache = {
        at: Date.now(), known: true, vip: data.vip === true,
        until: Number(data.vip_until) || 0,
        forever: data.forever === true };
    }
  } catch (e) { /* unknown stays unknown: fail closed */ }
  return serverVipEffective(serverVipCache);
}


/* JV_MAIL_V204 + JV_V208: open a prepared mailto/Gmail compose URL
   externally from plain mailto: / Gmail-compose navigation
   (anchor click, location change,
   window.open), which will-navigate used to drop silently
   because only https was opened externally. Only those two
   shapes are allowed; the user taps Send themselves. No silent
   send, no email password ever touches Jarvis. Recipient parity:
   email to ONE person is Normal; email to many people is VIP
   (max 50, duplicates count once). The shell counts recipients
   itself: VIP edition = 50; Normal edition = 1 unless the server
   confirms a redeemed VIP code for the signed-in account
   (refreshServerVip above), then 50 until that VIP expires. */
function mailRecipients(s) {
  try {
    const u = new URL(s);
    let parts = [];
    if (u.protocol === "mailto:") {
      parts.push(decodeURIComponent(u.pathname || ""));
      ["cc", "bcc"].forEach((k) => parts.push(u.searchParams.get(k) || ""));
    } else {
      ["to", "cc", "bcc"].forEach((k) => parts.push(u.searchParams.get(k) || ""));
    }
    const seen = new Set(); const out = [];
    parts.join(",").split(/[,;\s]+/).filter(Boolean).forEach((a) => {
      const key = a.toLowerCase();
      if (!seen.has(key)) { seen.add(key); out.push(a); }
    });
    return out;
  } catch (e) { return null; /* unparseable: fail closed */ }
}
function isValidMailAddress(a) {
  return /^[A-Za-z0-9.!#$%&'*+\/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+$/.test(a) &&
    a.length <= 254 && a.indexOf("..") === -1 &&
    a.split("@")[1].split(".").pop().length >= 2;
}
function isMailComposeUrl(url) {
  try {
    const u = new URL(url);
    if (u.protocol === "mailto:") return true;
    return u.protocol === "https:" &&
      u.hostname === "mail.google.com" &&
      (u.searchParams.get("view") === "cm" ||
       u.searchParams.has("to") || u.searchParams.has("cc") ||
       u.searchParams.has("bcc"));
  } catch (e) { return false; }
}
async function openMailComposeExternal(url) {
  try {
    const s = String(url || "");
    const okMailto = /^mailto:[^?\s]+(\?[^#]*)?$/.test(s);
    const okGmail = httpsHostIs(s, "mail.google.com");
    if (!okMailto && !okGmail) return { ok: false, error: "blocked" };
    const rcpts = mailRecipients(s);
    if (!rcpts || rcpts.length < 1) return { ok: false,
      error: "no-recipient",
      message: "Add at least one email address." };
    if (!rcpts.every(isValidMailAddress)) return { ok: false,
      error: "bad-address",
      message: "Check these email addresses: " + rcpts.join(", ") };
    let limit = IS_VIP_EDITION ? 50 : 1;
    let vipKnown = IS_VIP_EDITION;
    if (!IS_VIP_EDITION && rcpts.length > 1) {
      const st = await refreshServerVip();
      vipKnown = st.known;
      if (st.vip) limit = 50;
    }
    if (rcpts.length > limit) return { ok: false, error: "vip-only",
      message: IS_VIP_EDITION || limit === 50
        ? "VIP limit is 50 recipients total. You have " + rcpts.length + "."
        : vipKnown
          ? "Normal email is 1 person. Email to many people (up to 50) is VIP."
          : "Normal email is 1 person. Email to many people (up to 50) is VIP. If you redeemed a VIP code, stay signed in with data on and try again - the PC shell could not confirm VIP just now." };
    await shell.openExternal(s);
    return { ok: true };
  } catch (err) {
    return { ok: false, error: String(err && err.message || err) };
  }
}
/* External navigation: mail compose goes through the recipient
   limit check above; other https opens in the browser; every
   other scheme (file:/custom) is dropped. */
function openExternalNav(url) {
  if (isMailComposeUrl(url)) {
    openMailComposeExternal(url).catch(() => {});
    return;
  }
  openExternalHttps(url);
}

/* Session guards: permissions only for the bundled file interface;
   display capture (Live share) only from Jarvis, screen source only. */
function installSessionGuards() {
  try {
    const ses = session.defaultSession;
    const trusted = (url) => typeof url === "string" &&
      (url === "file://" || url.startsWith(APP_DIR_URL));
    const allowed = ["media", "notifications", "display-capture",
                     "clipboard-sanitized-write"];
    ses.setPermissionRequestHandler((wc, permission, cb, details) => {
      const url = (details && details.requestingUrl) || wc.getURL();
      cb(trusted(url) && allowed.indexOf(permission) !== -1);
    });
    ses.setPermissionCheckHandler((_wc, permission, origin) =>
      trusted(origin) && allowed.indexOf(permission) !== -1);
    ses.setDisplayMediaRequestHandler((request, cb) => {
      if (!trusted(request.frame && request.frame.url)) return cb({});
      desktopCapturer.getSources({ types: ["screen"] })
        .then((sources) => cb(sources[0] ? { video: sources[0] } : {}))
        .catch(() => cb({}));
    });
  } catch (e) { /* guards best-effort, never block launch */ }
}

function createMain() {
  mainWin = new BrowserWindow({
    width: 1240, height: 820, minWidth: 900, minHeight: 600,
    backgroundColor: "#050a12",
    icon: path.join(__dirname, "build", "icon.png"),
    autoHideMenuBar: true,
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      contextIsolation: true, /* preload exposes __JV_PC via contextBridge */
      nodeIntegrationInSubFrames: true, /* preload (edition flag) must run inside shell iframe */
      nodeIntegration: false, sandbox: true,
      webSecurity: true, allowRunningInsecureContent: false,
    },
  });
  mainWin.show(); mainWin.focus();
  mainWin.loadFile(APP_FILE).catch(() => {});
  mainWin.webContents.on("render-process-gone", () => {
    try { mainWin.loadFile(APP_FILE); } catch (e) {}
  });
  mainWin.webContents.on("did-fail-load", (_e, code, _desc, url) => {
    if (code !== -3 && url && url.indexOf("shell.html") !== -1) {
      setTimeout(() => { try { mainWin.loadFile(APP_FILE); } catch (e) {} }, 800);
    }
  });
  mainWin.webContents.setWindowOpenHandler(({ url }) => {
    if (httpsHostIs(url, "accounts.google.com") ||
        httpsHostIs(url, "jarvis-brain-wn4n.onrender.com")) {
      return { action: "allow", /* Google sign-in popup: no preload/edition */
        overrideBrowserWindowOptions: { autoHideMenuBar: true,
          webPreferences: { preload: undefined, contextIsolation: true,
            nodeIntegration: false, sandbox: true, webSecurity: true } } };
    }
    openExternalNav(url); /* JV_V208 mailto/Gmail compose: limit-checked */
    return { action: "deny" };
  });
  mainWin.webContents.on("will-navigate", (e, url) => {
    if (url.startsWith(APP_DIR_URL)) return; /* bundled offline interface only */
    if (!httpsHostIs(url, "accounts.google.com")) {
      e.preventDefault();
      openExternalNav(url); /* JV_V208 mailto opens via shell, limit-checked */
    }
  });
  const guardNav = (e, url) => {
    if (url.startsWith(APP_DIR_URL) ||
        httpsHostIs(url, "accounts.google.com")) return;
    e.preventDefault(); openExternalNav(url);
  };
  mainWin.webContents.on("will-frame-navigate", guardNav);
  mainWin.webContents.on("will-redirect", guardNav);
  mainWin.webContents.on("will-attach-webview", (e) => e.preventDefault());
  mainWin.on("close", (e) => {
    if (!quitting) { e.preventDefault(); mainWin.hide(); }
  });
  mainWin.on("closed", () => { mainWin = null; });
}

function createOrb() {
  const { width } = screen.getPrimaryDisplay().workAreaSize;
  orbWin = new BrowserWindow({
    width: 76, height: 76, x: width - 110, y: 120,
    frame: false, transparent: true, alwaysOnTop: true,
    resizable: false, skipTaskbar: true, hasShadow: false,
    webPreferences: {
      preload: path.join(__dirname, "orb-preload.js"),
      contextIsolation: true, nodeIntegration: false, sandbox: true,
    },
  });
  orbWin.loadFile(path.join(__dirname, "orb.html"));
  orbWin.setAlwaysOnTop(true, "screen-saver");
  orbWin.on("closed", () => { orbWin = null; });
}

function showMain(live) {
  if (!mainWin) createMain();
  mainWin.show(); mainWin.focus();
  if (live) {
    mainWin.webContents.executeJavaScript(
      "(function(){var f=document.getElementById('frame');var w=(f&&f.contentWindow)||window;w.jarvisOpenLive&&w.jarvisOpenLive()})()").catch(() => {});
  }
}


/* JV_WA_BOT_V204 + JV_MAIL_V204 shell menu spots: open Jarvis and ask
   the page to show its WhatsApp Bot / Email screen (WhatsApp Bot
   VIP + OFF/not connected, official Meta only, no pairing code,
   group tagged only, Busy joined, Send disabled while OFF; email
   1 person Normal, many people VIP). */
function openJarvisToolSpot(hook) {
  showMain(false);
  if (mainWin) mainWin.webContents.executeJavaScript(
    "(function(){var w=window;try{var f=document.getElementById('frame');if(f&&f.contentWindow)w=f.contentWindow;}catch(e){}var h=w['" + hook + "'];if(h&&h.open)return h.open();if(w.jarvisOpenTool)return w.jarvisOpenTool('" + hook + "');})()"
  ).catch(() => {});
}
function openWhatsAppBotSpot() { openJarvisToolSpot("__jvWhatsAppBot"); }
function openEmailManySpot() { openJarvisToolSpot("__jvEmailMany"); }

ipcMain.on("orb-move", (e, dx, dy) => {
  if (!orbWin || e.sender !== orbWin.webContents) return;
  dx = Math.max(-200, Math.min(200, Number(dx) || 0));
  dy = Math.max(-200, Math.min(200, Number(dy) || 0));
  const [x, y] = orbWin.getPosition();
  orbWin.setPosition(x + dx, y + dy);
});
ipcMain.on("orb-click", (e) => {
  if (orbWin && e.sender === orbWin.webContents) showMain(false);
});
ipcMain.on("orb-live", (e) => {
  if (orbWin && e.sender === orbWin.webContents) showMain(true);
});
ipcMain.on("orb-menu", (e) => {
  if (!orbWin || e.sender !== orbWin.webContents) return;
  Menu.buildFromTemplate([
    { label: "Open Jarvis", click: () => showMain(false) },
    { label: "Live", click: () => showMain(true) },
    { label: IS_VIP_EDITION ? "Morning Brief call (VIP)" : "Morning Brief call (VIP; redeemed code works in Jarvis)", click: () => openMorningBrief() },
    morningTimeMenuItem(),
    { label: "WhatsApp Bot (VIP, OFF - not connected)", click: () => openWhatsAppBotSpot() },
    { label: IS_VIP_EDITION ? "Email many people (VIP, up to 50)" : "Email (1 person Normal; many VIP up to 50)", click: () => openEmailManySpot() },
    { label: "Hide orb", click: () => orbWin && orbWin.hide() },
    { type: "separator" },
    { label: "Quit Jarvis", click: () => { quitting = true; app.quit(); } },
  ]).popup({ window: orbWin });
});

if (!app.requestSingleInstanceLock()) {
  app.quit();
} else {
  app.on("second-instance", () => showMain(false));
  app.whenReady().then(() => {
    loadMorningBriefTime(); /* userData path reliable after ready */
    try { /* JV_V220 wake catch-up + start catch-up */
      const { powerMonitor } = require("electron");
      if (powerMonitor && powerMonitor.on) {
        powerMonitor.on("resume", () => morningBriefTick());
      }
    } catch (e) { /* interval tick still catches up */ }
    morningBriefTick();
    /* file:// page -> backend API: strip Origin (backend 403s unknown
       origins) and add narrow CORS reply headers (origin null only) so chat works online while
       the interface itself is fully offline. */
    try {
      const ses = session.defaultSession;
      ses.webRequest.onBeforeSendHeaders(
        { urls: [BACKEND + "/*"] }, (details, cb) => {
          const h = Object.assign({}, details.requestHeaders);
          delete h.Origin; delete h.origin;
          /* Normal: never send VIP edition header (tamper-proofing) */
          Object.keys(h).forEach((k) => {
            if (/^x-jarvis-edition$/i.test(k)) delete h[k];
          });
          cb({ requestHeaders: h });
        });
      ses.webRequest.onHeadersReceived(
        { urls: [BACKEND + "/*"] }, (details, cb) => {
          const h = Object.assign({}, details.responseHeaders);
          /* No wildcard: the bundled file:// interface has the opaque
             origin "null", so allow exactly that and nothing else. */
          Object.keys(h).forEach((k) => {
            if (/^access-control-allow-(origin|methods|headers)$/i.test(k)) delete h[k];
          });
          h["Access-Control-Allow-Origin"] = ["null"];
          h["Access-Control-Allow-Methods"] = ["GET, POST, DELETE, OPTIONS"];
          h["Access-Control-Allow-Headers"] =
            ["Authorization, Content-Type, X-Admin-Token, X-Jarvis-Edition, X-Jarvis"];
          cb({ responseHeaders: h });
        });
    } catch (e) {}
    installSessionGuards();
    createMain();
    createOrb();
    const icon = nativeImage.createFromPath(
      path.join(__dirname, "build", "icon.png")).resize({ width: 16, height: 16 });
    try { tray = new Tray(icon); } catch (e) { tray = null; }
    if (tray) {
    tray.setToolTip("Jarvis v" + BUILD + " by TRY-OFF-NT");
    refreshTrayMenu = () => tray.setContextMenu(Menu.buildFromTemplate([
      { label: "Open Jarvis", click: () => showMain(false) },
      { label: "Live", click: () => showMain(true) },
    { label: IS_VIP_EDITION ? "Morning Brief call (VIP)" : "Morning Brief call (VIP; redeemed code works in Jarvis)", click: () => openMorningBrief() },
    morningTimeMenuItem(),
    { label: "WhatsApp Bot (VIP, OFF - not connected)", click: () => openWhatsAppBotSpot() },
    { label: IS_VIP_EDITION ? "Email many people (VIP, up to 50)" : "Email (1 person Normal; many VIP up to 50)", click: () => openEmailManySpot() },
      { label: "Show/hide orb", click: () => {
          if (!orbWin) createOrb();
          else if (orbWin.isVisible()) orbWin.hide(); else orbWin.show();
        } },
      { type: "separator" },
      { label: "Quit", click: () => { quitting = true; app.quit(); } },
    ]));
    refreshTrayMenu();
    tray.on("click", () => showMain(false)); }
    globalShortcut.register("Control+Alt+J", () => showMain(false));
    globalShortcut.register("Control+Alt+L", () => showMain(true));
  });
  app.on("window-all-closed", () => { /* tray app: stay alive */ });
  app.on("before-quit", () => {
    quitting = true;
    globalShortcut.unregisterAll();
  });
}
