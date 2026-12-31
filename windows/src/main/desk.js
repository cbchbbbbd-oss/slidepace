// The cards that lie on the desktop: one window behind all others. He carries it where he wants it, and it is there again the next time.
import { BrowserWindow, Menu, ipcMain, screen } from 'electron'; import { execFile } from 'node:child_process'; import fs from 'node:fs'; import path from 'node:path';

/** What a touch begins: then the program comes to the front as well. */
const COMES = /^(pomodoro|countdown|lecture|prayer|journey|stopwatch|open|choose)(:|$)/;

export function desk({ web, guard, unseen, bounds, remember, address, helper, main, show }) {
  let win = null, said = null, size = { width: 388, height: 400 }, held = null, times = [], laid = null;
  const area = b => screen.getDisplayMatching(b).workArea, inside = b => { const a = area(b); return { ...b, x: Math.round(Math.min(Math.max(b.x, a.x - 12), a.x + a.width - b.width + 12)), y: Math.round(Math.min(Math.max(b.y, a.y - 12), Math.max(a.y - 12, a.y + a.height - b.height + 12))) }; };
  /** A little helper of our own lays the window on the desktop. Without it the cards are an ordinary window that never takes the keyboard. */
  function lay() { if (process.platform !== 'win32' || !win || !fs.existsSync(helper)) return; const h = win.getNativeWindowHandle(), n = h.length === 8 ? h.readBigUInt64LE() : BigInt(h.readUInt32LE()); laid = null; execFile(helper, [String(n)], { windowsHide: true, timeout: 8000 }, e => { laid = !e; }); }
  function open() {
    const was = bounds('desk'), a = screen.getPrimaryDisplay().workArea, b = inside({ ...size, x: was?.x ?? a.x + a.width - size.width - 8, y: was?.y ?? a.y + 8 });
    const w = win = new BrowserWindow({ ...b, frame: false, transparent: true, resizable: false, maximizable: false, minimizable: false, fullscreenable: false, focusable: false, skipTaskbar: true, hasShadow: false, show: false, title: 'Trace', webPreferences: web });
    unseen(w); guard(w); w.loadURL(address); w.once('ready-to-show', () => { if (win !== w) return; w.showInactive(); lay(); });
    // when Windows begins its desktop anew it takes the window along: then it is laid there again, but not for ever
    w.on('closed', () => { if (win !== w) return; win = null; held = null; const now = Date.now(); times = [...times.filter(x => now - x < 6e4), now]; if (said && times.length < 5) setTimeout(() => { if (said && !win) open(); }, 2500); });
  }
  function shut() { said = null; const w = win; win = null; held = null; if (w && !w.isDestroyed()) { remember('desk', w); w.destroy(); } }
  const send = (...x) => win && !win.isDestroyed() && win.webContents.send(...x), touch = (what, away = false) => { if (COMES.test(what)) show(); if (what !== 'open') main()?.webContents.send('desk:do', what, away); };
  ipcMain.on('desk:state', (_, s) => { if (!s) return shut(); said = s; if (win) send('desk:state', s); else open(); });
  ipcMain.on('desk:ready', () => send('desk:state', said)); ipcMain.on('desk:do', (_, what) => touch(String(what)));
  ipcMain.on('desk:size', (_, width, height) => { size = { width: Math.min(1200, Math.ceil(width)), height: Math.min(2000, Math.ceil(height)) }; if (win && !held) win.setBounds(inside({ ...win.getBounds(), ...size })); });
  ipcMain.on('desk:move', (_, what) => {
    if (!win) return; const c = screen.getCursorScreenPoint(); if (what === 'take') { held = { c, b: win.getBounds() }; return; } if (!held) return; const b = { ...held.b, ...size, x: held.b.x + c.x - held.c.x, y: held.b.y + c.y - held.c.y };
    if (what === 'go') return win.setBounds(b); held = null; win.setBounds(inside(b)); remember('desk', win);
  });
  ipcMain.on('desk:menu', () => { const w = said?.words; if (!w || !win) return; const go = k => () => touch(k); Menu.buildFromTemplate([{ label: w.open, click: go('open') }, { label: w.choose, click: go('choose') }, { type: 'separator' }, { label: w.less, enabled: said.cups > 0, click: go('uncoffee') }, { type: 'separator' }, { label: w.hide, click: go('hide') }]).popup({ window: win }); });
  const again = () => { if (win && !held) win.setBounds(inside(win.getBounds())); }; return { touch, shut, watch: () => { for (const e of ['display-removed', 'display-metrics-changed']) screen.on(e, again); }, get on() { return !!said; }, get win() { return win; }, get laid() { return laid; }, helper };
}
