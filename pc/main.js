/* Jarvis for PC (Windows) — own code, Electron shell.
   Loads the live Jarvis backend /app (desktop layout JV_PC_DESKTOP),
   floating orb window, global shortcuts. FREE edition: no VIP flag. */
const { app, BrowserWindow, Tray, Menu, globalShortcut, ipcMain,
        shell, nativeImage, screen } = require("electron");
const path = require("path");

const APP_URL = "https://jarvis-brain-wn4n.onrender.com/app?build=183";
let mainWin = null;
let orbWin = null;
let tray = null;
let quitting = false;

function createMain() {
  mainWin = new BrowserWindow({
    width: 1240, height: 820, minWidth: 900, minHeight: 600,
    backgroundColor: "#050a12",
    icon: path.join(__dirname, "build", "icon.png"),
    autoHideMenuBar: true,
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      contextIsolation: false, /* preload sets __JV_PC for the page */
      nodeIntegration: false,
    },
  });
  mainWin.loadURL(APP_URL);
  mainWin.webContents.setWindowOpenHandler(({ url }) => {
    if (/accounts\.google\.com|jarvis-brain-wn4n\.onrender\.com/.test(url)) {
      return { action: "allow" }; /* Google sign-in popup */
    }
    shell.openExternal(url);
    return { action: "deny" };
  });
  mainWin.webContents.on("will-navigate", (e, url) => {
    if (!url.startsWith("https://jarvis-brain-wn4n.onrender.com") &&
        !url.startsWith("https://accounts.google.com")) {
      e.preventDefault();
      shell.openExternal(url);
    }
  });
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
      contextIsolation: false, nodeIntegration: false,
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
      "window.jarvisOpenLive && window.jarvisOpenLive()").catch(() => {});
  }
}

ipcMain.on("orb-move", (_e, dx, dy) => {
  if (!orbWin) return;
  const [x, y] = orbWin.getPosition();
  orbWin.setPosition(x + dx, y + dy);
});
ipcMain.on("orb-click", () => showMain(false));
ipcMain.on("orb-live", () => showMain(true));
ipcMain.on("orb-menu", () => {
  Menu.buildFromTemplate([
    { label: "Open Jarvis", click: () => showMain(false) },
    { label: "Live", click: () => showMain(true) },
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
    createMain();
    createOrb();
    const icon = nativeImage.createFromPath(
      path.join(__dirname, "build", "icon.png")).resize({ width: 16, height: 16 });
    tray = new Tray(icon);
    tray.setToolTip("Jarvis by TRY-OFF-NT");
    tray.setContextMenu(Menu.buildFromTemplate([
      { label: "Open Jarvis", click: () => showMain(false) },
      { label: "Live", click: () => showMain(true) },
      { label: "Show/hide orb", click: () => {
          if (!orbWin) createOrb();
          else if (orbWin.isVisible()) orbWin.hide(); else orbWin.show();
        } },
      { type: "separator" },
      { label: "Quit", click: () => { quitting = true; app.quit(); } },
    ]));
    tray.on("click", () => showMain(false));
    globalShortcut.register("Control+Alt+J", () => showMain(false));
    globalShortcut.register("Control+Alt+L", () => showMain(true));
  });
  app.on("window-all-closed", () => { /* tray app: stay alive */ });
  app.on("before-quit", () => {
    quitting = true;
    globalShortcut.unregisterAll();
  });
}
