const { contextBridge, ipcRenderer } = require("electron");
/* Orb bridge only on the bundled orb page. */
try {
  const __u = new URL(window.location.href);
  if (__u.protocol === "file:" && /orb\.html$/.test(__u.pathname))
    contextBridge.exposeInMainWorld("__jvOrb", {
  move: (dx, dy) => ipcRenderer.send("orb-move", dx, dy),
  click: () => ipcRenderer.send("orb-click"),
  live: () => ipcRenderer.send("orb-live"),
  menu: () => ipcRenderer.send("orb-menu"),
    });
} catch (e) { /* no bridge off the orb page */ }
