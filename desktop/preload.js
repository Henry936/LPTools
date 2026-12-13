// The only bridge between the dashboard page and the computer: picking a backup folder and writing LP Tools backup files
// into it.
const { contextBridge, ipcRenderer } = require('electron');
contextBridge.exposeInMainWorld('lpDesktop', {
  getFolder: () => ipcRenderer.invoke('lp:getFolder'),
  chooseFolder: () => ipcRenderer.invoke('lp:chooseFolder'),
  writeFile: (name, text) => ipcRenderer.invoke('lp:writeFile', name, text),
  listFiles: () => ipcRenderer.invoke('lp:listFiles'),
  removeFile: name => ipcRenderer.invoke('lp:removeFile', name),
  info: () => ipcRenderer.invoke('lp:info'),
});
