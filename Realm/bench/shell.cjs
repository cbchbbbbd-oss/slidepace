// The window of the laptop app without the app around it: shows one page, for the tests of the kingdom.
const { app, BrowserWindow } = require('electron');
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required');
app.whenReady().then(() => { const [w, h] = (process.env.SIZE ?? '1194x834').split('x').map(Number), b = new BrowserWindow({ width: w, height: h, useContentSize: true, frame: false, show: process.platform !== 'win32', skipTaskbar: true, webPreferences: { backgroundThrottling: false } }); if (process.platform === 'win32') { b.setOpacity(0); b.setIgnoreMouseEvents(true); b.webContents.setAudioMuted(true); b.showInactive(); } b.loadURL(process.env.PAGE ?? 'about:blank'); });
app.on('window-all-closed', () => app.quit());
