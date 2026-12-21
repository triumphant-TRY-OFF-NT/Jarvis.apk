const { ipcRenderer } = require("electron");
window.__jvOrb = {
  move: (dx, dy) => ipcRenderer.send("orb-move", dx, dy),
  click: () => ipcRenderer.send("orb-click"),
  live: () => ipcRenderer.send("orb-live"),
  menu: () => ipcRenderer.send("orb-menu"),
};
