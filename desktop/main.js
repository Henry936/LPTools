// LP Tools desktop: the dashboard in its own window, starting at login and running in the tray (refreshes, alerts and
// daily backups carry on with the window closed). Quit from the tray icon.
const { app, BrowserWindow, Tray, Menu, ipcMain, dialog, nativeImage, shell, Notification } = require('electron');
const path = require('path');
const fs = require('fs');
// (Phone & widget access, a small local server for an iPhone app, was removed in v1.2.3 at the user's request.)

if (!app.requestSingleInstanceLock()) { app.quit(); process.exit(0); }

const HIDDEN_ARG = '--hidden';
let win = null, tray = null, quitting = false;

// small settings file next to the app's own data (backup folder, first-run flags)
const cfgFile = () => path.join(app.getPath('userData'), 'desktop.json');
const readCfg = () => { try { return JSON.parse(fs.readFileSync(cfgFile(), 'utf8')); } catch { return {}; } };
const writeCfg = c => { try { fs.mkdirSync(path.dirname(cfgFile()), { recursive: true }); fs.writeFileSync(cfgFile(), JSON.stringify(c, null, 2)); } catch {} };
const setCfg = patch => writeCfg({ ...readCfg(), ...patch });

const icon = nativeImage.createFromPath(path.join(__dirname, 'build', 'icon256.png'));
const trayIcon = nativeImage.createFromPath(path.join(__dirname, process.platform === 'darwin' ? 'tray16.png' : 'tray.png'));

function loginEnabled() { return app.getLoginItemSettings({ args: [HIDDEN_ARG] }).openAtLogin; }
function setLogin(on) { app.setLoginItemSettings({ openAtLogin: on, openAsHidden: true, args: [HIDDEN_ARG] }); setCfg({ login: on }); }

function show() {
  if (!win) createWindow(true);
  if (win.isMinimized()) win.restore();
  win.show(); win.focus();
}

function createWindow(visible) {
  win = new BrowserWindow({
    width: 1440, height: 960, minWidth: 900, minHeight: 600, show: false, title: 'LP Tools', icon,
    backgroundColor: '#0d1016', autoHideMenuBar: true,
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false, backgroundThrottling: false },
  });
  win.loadFile(path.join(__dirname, 'app', 'LPTool.html'));
  win.once('ready-to-show', () => { if (visible) win.show(); });
  // links (explorers, DeBank, Aero, Pendle…) open in your normal browser
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https?:/i.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (e, url) => { if (/^https?:/i.test(url)) { e.preventDefault(); shell.openExternal(url); } });
  // closing the window keeps it running in the tray
  win.on('close', e => {
    if (quitting) return;
    e.preventDefault(); win.hide();
    win.webContents.executeJavaScript('window.lpHome && window.lpHome()').catch(() => {}); // reopens on your own wallets, not a group's
    if (!readCfg().trayTold && Notification.isSupported()) {
      new Notification({ title: 'LP Tools is still running', body: 'It keeps checking your positions in the background. Right-click the tray icon to open it or quit.', icon }).show();
      setCfg({ trayTold: true });
    }
  });
}

function buildTray() {
  tray = new Tray(trayIcon);
  tray.setToolTip('LP Tools');
  const menu = () => Menu.buildFromTemplate([
    { label: 'Open LP Tools', click: show },
    { label: 'Reload', click: () => { if (win) win.reload(); } },
    { type: 'separator' },
    { label: 'Start when I log in', type: 'checkbox', checked: loginEnabled(), click: m => setLogin(m.checked) },
    { label: 'Open data folder', click: () => shell.openPath(app.getPath('userData')) },
    { type: 'separator' },
    { label: 'Quit LP Tools', click: () => { quitting = true; app.quit(); } },
  ]);
  tray.setContextMenu(menu());
  tray.on('right-click', () => tray.setContextMenu(menu()));
  tray.on('click', show);
  tray.on('double-click', show);
}


// ---- backups to a real folder (the page calls these through preload.js) ----
const backupDir = () => readCfg().backupDir || null;
const safeName = n => { const b = path.basename(String(n || '')); if (!/^lptool-[\w.-]+\.json$/i.test(b)) throw new Error('unexpected file name'); return b; };
ipcMain.handle('lp:getFolder', () => { const d = backupDir(); return d && fs.existsSync(d) ? d : null; });
ipcMain.handle('lp:chooseFolder', async () => {
  const r = await dialog.showOpenDialog(win, { title: 'Choose a folder for LP Tools backups', properties: ['openDirectory', 'createDirectory'], defaultPath: backupDir() || app.getPath('documents') });
  if (r.canceled || !r.filePaths[0]) return null;
  setCfg({ backupDir: r.filePaths[0] }); return r.filePaths[0];
});
ipcMain.handle('lp:writeFile', (e, name, text) => { const d = backupDir(); if (!d) throw new Error('no backup folder'); fs.writeFileSync(path.join(d, safeName(name)), String(text)); return true; });
ipcMain.handle('lp:listFiles', () => { const d = backupDir(); if (!d || !fs.existsSync(d)) return []; return fs.readdirSync(d).filter(n => /^lptool-.*\.json$/i.test(n)); });
ipcMain.handle('lp:removeFile', (e, name) => { const d = backupDir(); if (!d) return false; fs.rmSync(path.join(d, safeName(name)), { force: true }); return true; });
ipcMain.handle('lp:info', () => ({ version: app.getVersion(), login: loginEnabled() }));

app.on('second-instance', show);
app.on('before-quit', () => { quitting = true; });
app.on('window-all-closed', e => { /* stay in the tray */ });

app.whenReady().then(() => {
  if (process.platform === 'win32') app.setAppUserModelId('com.lptools.desktop');
  if (readCfg().login === undefined) setLogin(true); // on by default; untick in the tray menu
  const startedHidden = process.argv.includes(HIDDEN_ARG) || app.getLoginItemSettings().wasOpenedAsHidden;
  createWindow(!startedHidden);
  buildTray();
  app.on('activate', show); // macOS dock click
});
