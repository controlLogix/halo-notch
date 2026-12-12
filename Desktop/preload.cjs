const { contextBridge, ipcRenderer, webUtils } = require("electron");
contextBridge.exposeInMainWorld("halo", {
  call: (cmd, payload) => ipcRenderer.invoke("halo", cmd, payload),
  on: (name, callback) => {
    if (["size", "tab", "refresh"].includes(name))
      ipcRenderer.on(name, (_, value) => callback(value));
  },
  filePath: (file) => webUtils.getPathForFile(file),
});
