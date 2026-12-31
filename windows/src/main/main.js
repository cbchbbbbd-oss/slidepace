// SlidePace for Windows: the windows, the files on this laptop, the tray, the keys, and the way to Google Drive.
import { app, BrowserWindow, Menu, Notification, Tray, dialog, globalShortcut, ipcMain, nativeImage, nativeTheme, net, powerMonitor, powerSaveBlocker, protocol, safeStorage, screen, session, shell } from 'electron';
import { forest } from './forest.js'; import { Place } from './place.js'; import { desk } from './desk.js'; import fs from 'node:fs'; import path from 'node:path'; import { Readable } from 'node:stream'; import { pathToFileURL, fileURLToPath } from 'node:url';

const here = import.meta.dirname ?? path.dirname(fileURLToPath(import.meta.url)), args = process.argv, testing = args.includes('--sp-test'), quiet = testing && args.includes('--sp-quiet'), flag = n => args.find(a => a.startsWith(`--${n}=`))?.slice(n.length + 3);
const ID = 'io.github.slidepace.windows'; app.setAppUserModelId(ID); if (flag('data')) app.setPath('userData', path.resolve(flag('data')));
const alone = testing || app.requestSingleInstanceLock(), lectures = l => l.filter(a => /\.(pdf|pptx)$/i.test(a) && fs.existsSync(a)); if (!alone || args.includes('--quit')) app.exit();
// a second start only brings the window back, with the lecture that was opened; the installer asks with --quit, and then the app makes room for its new version
app.on('second-instance', (_, argv) => { if (argv.includes('--quit')) { quitting = true; return app.quit(); } const asked = askedOf(argv); if (asked) return cards.touch(asked, true); show(); const f = lectures(argv); if (f.length) main?.webContents.send('files', f); });
ipcMain.handle('files:first', () => lectures(args.slice(1)));

const home = app.getPath('userData'), file = (...p) => path.join(home, ...p), UI = path.join(here, 'ui'), ORIGIN = 'app://slidepace';
let main = null, mini = null, tray = null, quitting = false, blocker = null, library = '{}', state = {};

// MARK: files. Everything he studied is written to the ledger first, and nothing in it is ever changed.

/** Another program may hold a file for a moment: a virus scanner, a backup. That is waited for. */
const nap = ms => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms), busy = e => ['EBUSY', 'EPERM', 'EACCES', 'EMFILE', 'ENFILE', 'UNKNOWN'].includes(e.code), patient = (f, tries, ms) => { for (let i = 1; ; i++) try { return f(); } catch (e) { if (!busy(e) || i >= tries) throw e; nap(ms); } };
/** A whole file is written beside the old one and then takes its place, so a power cut never leaves half of it. */
function replace(f, data) { fs.mkdirSync(path.dirname(f), { recursive: true }); const t = f + '.new', d = fs.openSync(t, 'w'); try { fs.writeFileSync(d, data); fs.fsyncSync(d); } finally { fs.closeSync(d); } if (fs.existsSync(f)) try { fs.copyFileSync(f, f + '.before'); } catch { /* the old copy is only a spare */ } patient(() => fs.renameSync(t, f), 40, 25); }
/** null: there is no such file. A file that is there but cannot be read just now is never taken for nothing: the program would begin empty, and write that down. */
const held = f => { if (testing && fs.existsSync(file('held'))) throw Object.assign(new Error('somebody holds ' + path.basename(f)), { code: 'EBUSY' }); }, read = f => patient(() => { held(f); try { return fs.readFileSync(f, 'utf8'); } catch (e) { if (e.code === 'ENOENT' || e.code === 'ENOTDIR') return null; throw e; } }, 80, 75), whole = t => { try { JSON.parse(t); return true; } catch { return false; } };
function readData() { const t = read(file('data.json')); if (t && whole(t)) return t; const old = read(file('data.json.before')); return old && whole(old) ? old : null; }
const everything = () => ({ data: readData(), ledger: read(file('ledger.jsonl')), live: read(file('live.json')), settings: read(file('settings.json')), places: read(file('places.json')), twin: read(file('twin.json')) });
ipcMain.handle('disk:load', () => { for (;;) try { return everything(); } catch (e) { if (testing || dialog.showMessageBoxSync({ type: 'warning', title: 'Trace', message: 'Your study data cannot be read right now.\nما أقدر أقرأ بيانات مذاكرتك الآن.', detail: 'Another program is holding the files. Close it and try again. Nothing is lost.\nفي برنامج ثاني ماسك الملفات. سكّره وجرّب مرة ثانية. ما ضاع شي.\n\n' + e.message, buttons: ['Try again · جرّب', 'Quit · خروج'], defaultId: 0, cancelId: 1, noLink: true }) === 1) { app.exit(); throw e; } } });
ipcMain.on('disk:append', (e, text) => { try { fs.mkdirSync(home, { recursive: true }); const d = fs.openSync(file('ledger.jsonl'), 'a'); try { fs.writeSync(d, text); fs.fsyncSync(d); } finally { fs.closeSync(d); } e.returnValue = true; } catch (x) { e.returnValue = x.message; } });
ipcMain.on('disk:save', (e, text) => { try { replace(file('data.json'), text); e.returnValue = true; } catch (x) { e.returnValue = x.message; } });
ipcMain.on('disk:live', (e, text) => { try { if (text) replace(file('live.json'), text); else fs.rmSync(file('live.json'), { force: true }); e.returnValue = true; } catch (x) { e.returnValue = x.message; } });
for (const [k, n] of [['settings', 'settings.json'], ['places', 'places.json'], ['twin', 'twin.json']]) ipcMain.on('disk:' + k, (_, text) => { try { replace(file(n), text); } catch { /* tried again with the next change */ } if (k === 'settings') wear(chosen(text)); });
const safe = n => /^[\w-]{1,80}\.(jpg|png|webp)$/.test(n);
ipcMain.handle('picture:keep', (_, folder, name, bytes) => { if (!['books', 'covers', 'mine'].includes(folder) || !(safe(name) || (folder === 'mine' && FILM.test(name)))) return false; replace(file(folder, name), Buffer.from(bytes)); fs.rmSync(file(folder, name + '.before'), { force: true }); return true; });
ipcMain.handle('picture:read', (_, folder, name) => { if (!['books', 'covers', 'mine'].includes(folder) || !safe(name)) return null; try { return fs.readFileSync(file(folder, name)); } catch { return null; } });
ipcMain.handle('picture:drop', (_, folder, name) => { if (['books', 'covers', 'mine'].includes(folder) && safe(name)) fs.rmSync(file(folder, name), { force: true }); });
const FILM = /^my-[a-z0-9]{4,12}\.(mp4|webm|mov|m4v|gif)$/;
/** A film of his own is copied into the app; the pages play it from there, piece by piece. */
ipcMain.handle('film:keep', async (_, from, id) => { const name = `${id}${path.extname(from).toLowerCase()}`; try { if (!FILM.test(name) || fs.statSync(from).size > 6e8) return null; fs.mkdirSync(file('mine'), { recursive: true }); await fs.promises.copyFile(from, file('mine', name)); return name; } catch { return null; } });
/** A film that is short enough to go over to the iPad. */
ipcMain.handle('film:read', (_, name) => { try { return FILM.test(name) && fs.statSync(file('mine', name)).size < 7e6 ? fs.readFileSync(file('mine', name)) : null; } catch { return null; } });
ipcMain.handle('world:drop', (_, id) => { if (!/^my-[a-z0-9]{4,12}$/.test(id)) return; for (const f of fs.existsSync(file('mine')) ? fs.readdirSync(file('mine')) : []) if (f.startsWith(id)) fs.rmSync(file('mine', f), { force: true }); });
function film(request, name) {
  const f = file('mine', name); let size = 0; try { size = fs.statSync(f).size; } catch { return new Response('', { status: 404 }); } const m = /bytes=(\d+)-(\d*)/.exec(request.headers.get('range') ?? ''), a = m ? +m[1] : 0, b = m && m[2] ? Math.min(size - 1, +m[2]) : size - 1; if (a > b) return new Response('', { status: 416, headers: { 'Content-Range': `bytes */${size}` } });
  return new Response(Readable.toWeb(fs.createReadStream(f, { start: a, end: b })), { status: m ? 206 : 200, headers: { 'Content-Type': { '.webm': 'video/webm', '.gif': 'image/gif' }[path.extname(f)] ?? 'video/mp4', 'Accept-Ranges': 'bytes', 'Content-Length': String(b - a + 1), ...(m ? { 'Content-Range': `bytes ${a}-${b}/${size}` } : {}) } });
}
ipcMain.handle('picture:list', (_, folder) => { try { return fs.readdirSync(file(folder)).filter(safe); } catch { return []; } });

// MARK: the times of prayer, from the one page of the religious affairs office in Lefkoşa. Nothing of his goes there.
ipcMain.handle('prayers:page', async () => {
  if (testing) try { return fs.readFileSync(file('saved', 'prayers.html'), 'utf8'); } catch { return null; }
  try { const c = new AbortController(), t = setTimeout(() => c.abort(), 25e3), r = await net.fetch('https://www.kktcdinisleri.com/namaz-vakitleri', { signal: c.signal, credentials: 'omit', cache: 'no-store' }), x = r.ok ? await r.text() : null; clearTimeout(t); return x && x.length < 4e6 ? x : null; } catch { return null; }
});

// MARK: the secret of the relay. Windows locks it to his account; it is never shown again and never leaves this process.

const secrets = () => { try { const o = JSON.parse(safeStorage.decryptString(patient(() => fs.readFileSync(file('relay.bin')), 40, 50))); return o && o.url ? o : null; } catch { return null; } };
ipcMain.handle('relay:has', () => { const s = secrets(); return { url: s?.url ?? '', token: !!s?.token }; });
ipcMain.handle('relay:forget', () => { fs.rmSync(file('relay.bin'), { force: true }); fs.rmSync(file('relay.bin.before'), { force: true }); });
const FOLDER = 'SlidePace', MAY_WRITE = /^SlidePace-(laptop|book-[0-9A-Fa-f-]{36}|picture-cover-\d{4}-\d\d|picture-my-[a-z0-9]{4,12})\.json$/, MAY_READ = /^SlidePace-(laptop|backup|ipad|content|book-[0-9A-Fa-f-]{36}|picture-cover-\d{4}-\d\d|picture-my-[a-z0-9]{4,12})\.json$/;
/** One question to his own relay. This laptop writes its own file, the pictures of books and his own covers and backgrounds, and nothing else in his Drive. */
let lastDaily = 0;
async function ask(s, action, name, content) {
  if (!s?.token) return { ok: false, error: 'not set' }; if (action === 'save' ? !MAY_WRITE.test(name) : action === 'get' ? !MAY_READ.test(name) : !['ping', 'list'].includes(action)) return { ok: false, error: 'not allowed' };
  // one copy of the day is enough every half an hour
  const daily = action === 'save' && name === 'SlidePace-laptop.json' && Date.now() - lastDaily > 18e5; if (daily) lastDaily = Date.now(); if (action === 'list') name = 'x';
  try { const c = new AbortController(), t = setTimeout(() => c.abort(), 90e3), r = await net.fetch(s.url, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ action, folder: FOLDER, name, content, keepDaily: daily, token: s.token }), redirect: 'follow', signal: c.signal }), text = await r.text(); clearTimeout(t); let j = null; try { j = JSON.parse(text); } catch { return { ok: false, error: 'no answer' }; } return { ok: j.ok === true, error: j.error ?? null, content: action === 'get' ? j.content ?? '' : undefined, files: action === 'list' && Array.isArray(j.files) ? j.files.map(f => ({ name: String(f.name), updated: String(f.updated) })) : undefined }; }
  catch (e) { return { ok: false, error: e.name === 'AbortError' ? 'slow' : 'offline' }; }
}
/** A new link and token are tried first. Only when the relay answers are they locked away; until then the old ones stay. */
ipcMain.handle('relay:set', async (_, url, token) => {
  const old = secrets(), s = { url: String(url || '').trim(), token: String(token || '').trim() || old?.token || '' }; if (!/^https:\/\/script\.google\.com\/macros\/s\/[\w-]+\/exec$/.test(s.url) && !(testing && /^http:\/\/(localhost|127\.0\.0\.1)[:/]/.test(s.url))) return { ok: false, error: 'link' }; if (!s.token) return { ok: false, error: 'token' };
  const p = await ask(s, 'ping'); if (!p.ok) return { ok: false, error: p.error ?? 'no answer' }; try { replace(file('relay.bin'), safeStorage.encryptString(JSON.stringify(s))); fs.rmSync(file('relay.bin.before'), { force: true }); return { ok: true }; } catch { return { ok: false, error: 'locked' }; }
});
ipcMain.handle('relay:call', (_, action, name, content) => ask(secrets(), action, name, content));

// MARK: Forest
forest({ file, replace, testing, flag, parent: () => main });

// MARK: windows

const web = { preload: path.join(here, 'preload.cjs'), contextIsolation: true, sandbox: true, nodeIntegration: false, spellcheck: false, backgroundThrottling: false, autoplayPolicy: 'no-user-gesture-required', additionalArguments: testing ? ['--sp-test', `--sp-dir=${home}`] : [] };
function guard(w) { w.webContents.setWindowOpenHandler(({ url }) => { if (/^https:\/\//.test(url)) shell.openExternal(url); return { action: 'deny' }; }); w.webContents.on('will-navigate', (e, url) => { if (!url.startsWith(ORIGIN)) { e.preventDefault(); if (/^https:\/\//.test(url)) shell.openExternal(url); } }); }
const bounds = k => { try { const b = JSON.parse(read(file('windows.json')))[k], d = screen.getDisplayMatching(b).workArea; return b.x + b.width > d.x + 40 && b.y > d.y - 10 && b.x < d.x + d.width - 40 && b.y < d.y + d.height - 40 ? b : null; } catch { return null; } };
const remember = (k, w) => { if (!w || w.isDestroyed() || w.isMinimized()) return; let o = {}; try { o = JSON.parse(read(file('windows.json'))) ?? {}; } catch { /* first time */ } o[k] = { ...w.getNormalBounds(), full: w.isMaximized(), ...(k === 'mini' ? spot.drawn : {}) }; try { replace(file('windows.json'), JSON.stringify(o)); } catch { /* only a comfort */ } };
function open() {
  const b = bounds('main'), size = flag('size')?.split('x').map(Number); main = new BrowserWindow({ width: size?.[0] ?? b?.width ?? 1380, height: size?.[1] ?? b?.height ?? 880, ...(b && !size ? { x: b.x, y: b.y } : {}), minWidth: 940, minHeight: 620, show: false, frame: false, titleBarStyle: 'hidden', backgroundColor: '#0c0d14', icon: path.join(UI, 'icon.png'), webPreferences: web }); unseen(main);
  if (b?.full && !size) main.maximize(); guard(main); main.loadURL(ORIGIN + '/index.html'); // it is shown when its first picture stands, not before: no white flash, no empty window
  let shown = args.includes('--hidden'); const first = () => { if (!shown && main) { shown = true; main.show(); } }; ipcMain.once('page:ready', first); setTimeout(first, 6000);
  main.on('close', e => { remember('main', main); if (!quitting && (state.session || state.stay || cards.on) && !testing) { e.preventDefault(); main.hide(); if (state.session && !mini) floating(true); } }); main.on('closed', () => { main = null; if (!quitting && !testing) app.quit(); });
  const say = () => main && !main.isDestroyed() && main.webContents.send('window', { max: main.isMaximized(), full: main.isFullScreen(), focus: main.isFocused(), seen: main.isVisible() && !main.isMinimized(), away: !main.isVisible() || main.isMinimized() || covered }); let covered = false; const other = () => { covered = false; if (quiet || !main || main.isDestroyed() || main.isFocused() || !main.isVisible() || main.isMinimized() || BrowserWindow.getFocusedWindow()) return; const b = main.getBounds(), d = screen.getDisplayMatching(b); covered = b.width * b.height > d.workArea.width * d.workArea.height * 0.8 && screen.getDisplayNearestPoint(screen.getCursorScreenPoint()).id === d.id; if (covered) say(); }; main.on('blur', () => setTimeout(other, 450)); main.on('focus', () => { covered = false; }); for (const k of ['maximize', 'unmaximize', 'enter-full-screen', 'leave-full-screen', 'focus', 'blur', 'show', 'hide', 'minimize', 'restore']) main.on(k, say); main.on('focus', hush);
}
/** Tried out on a computer that somebody is working at: nothing is seen, heard or in the way. */
const unseen = w => { if (quiet) { w.setOpacity(0); w.setIgnoreMouseEvents(true); w.setSkipTaskbar(true); w.webContents.setAudioMuted(true); } };
function show() { if (!main) return open(); if (main.isMinimized()) main.restore(); if (quiet) return main.showInactive(); main.show(); main.focus(); }
/** The small window: where it stands and how big it is (place.js). */
const spot = new Place(), shape = spot.shape, area = b => screen.getDisplayMatching(b).workArea, side = () => mini?.webContents.send('mini:side', spot.hand);
function reshape() { if (!mini || mini.isDestroyed()) return; const b = mini.getBounds(), to = spot.beside(b, area(b)); side(); watch(); if (['x', 'y', 'width', 'height'].every(k => Math.abs(b[k] - to[k]) < 1)) return; clearInterval(glide); mini.setBounds(to); remember('mini', mini); }
const sized = () => main?.webContents.send('mini:scale', { scale: shape.scale, ...(shape.free ? { w: shape.w, h: shape.h } : {}) });
// the cards on the desktop, and what is asked for from the taskbar's list: SlidePace.exe --do=pomodoro:90
const cards = desk({ web, guard, unseen, bounds, remember, address: ORIGIN + '/desk.html', helper: app.isPackaged ? path.join(process.resourcesPath, 'TraceDesk.exe') : path.join(here, '../helper/TraceDesk.exe'), main: () => main, show }), askedOf = l => { const a = l.find(x => x.startsWith('--do='))?.slice(5) ?? ''; return /^[a-z]{3,12}(:\d{1,3})?$/.test(a) ? a : null; };
ipcMain.once('page:ready', () => { const a = askedOf(args); if (a) cards.touch(a, true); });
ipcMain.on('mini:shape', (_, s) => { if (spot.take(s)) reshape(); });
/** On the empty parts of that window a click goes to whatever lies behind it. `said`: the words are out, whether the mouse is there or not. `asking`: its menu is open, and as long as it is nothing about the window changes. */
let eyes = 0, near = null, said = false, asking = false; ipcMain.on('mini:said', (_, v) => { said = !!v; });
function watch() {
  clearInterval(eyes); near = null; if (!mini || quiet) return; if (!spot.wing) return mini.setIgnoreMouseEvents(false);
  const look = () => { if (!mini || mini.isDestroyed()) return clearInterval(eyes); const on = !!held_ || asking || spot.over(screen.getCursorScreenPoint(), mini.getBounds(), shape.always || said || near); if (on === near) return; near = on; mini.setIgnoreMouseEvents(!on); mini.webContents.send('mini:near', on); }; eyes = setInterval(look, 50); look();
}
/** He carries it, or pulls it by a corner (`let`: he only pressed it, and nothing has moved). Let go near an edge of the screen, it glides the rest of the way and rests there. */
let held_ = null, glide = 0; ipcMain.on('mini:move', (_, what, corner) => {
  if (!mini || mini.isDestroyed()) return; if (what === 'bigger' || what === 'smaller') { spot.step(what === 'bigger'); reshape(); sized(); return; }
  const c = screen.getCursorScreenPoint(); if (what === 'take') { clearInterval(glide); held_ = { c, b: mini.getBounds(), corner: ['nw', 'ne', 'sw', 'se'].includes(corner) ? corner : null, was: { ...shape, ...spot.frame } }; return; } if (what === 'let') held_ = null; if (!held_) return;
  const { b, was } = held_, dx = c.x - held_.c.x, dy = c.y - held_.c.y;
  if (held_.corner) { if (what === 'put') { held_ = null; reshape(); remember('mini', mini); sized(); return; } mini.setBounds(spot.pulled(b, was, held_.corner, dx, dy)); return; }
  const to = { ...b, x: b.x + dx, y: b.y + dy }; if (what === 'go') { mini.setBounds(to); return; } held_ = null; const end = spot.rest(to, screen.getDisplayNearestPoint(c).workArea); side(); settle(to, end);
});
function settle(from, to) {
  if (Math.hypot(to.x - from.x, to.y - from.y) < 1 || quiet) { mini.setBounds(to); remember('mini', mini); return; }
  const w = mini, t0 = Date.now(), long = 320; glide = setInterval(() => { if (w.isDestroyed()) return clearInterval(glide); const t = Math.min(1, (Date.now() - t0) / long), k = 1 - Math.exp(-6 * t) * (1 + 6 * t) * (1 - t); w.setBounds({ ...to, x: Math.round(from.x + (to.x - from.x) * k), y: Math.round(from.y + (to.y - from.y) * k) }); if (t === 1) { clearInterval(glide); remember('mini', w); } }, 8);
}
/** What a click with the other button offers. The words come from the page; what he picks goes back to it. */
ipcMain.handle('mini:menu', (_, list) => new Promise(done => { if (!mini || mini.isDestroyed()) return done(null); let got = null; const build = l => l.slice(0, 24).map(x => x === '-' ? { type: 'separator' } : { label: String(x.label), enabled: x.off !== true, ...(x.sub ? { submenu: build(x.sub) } : { type: x.on === undefined ? 'normal' : x.one ? 'radio' : 'checkbox', checked: !!x.on, click: () => { got = x.id; } }) }); const m = Menu.buildFromTemplate(build(list)); if (testing) global.sp.menu = { items: list, pick: id => { got = id; done(got); } }; if (quiet) return; asking = true; m.popup({ window: mini, callback: () => { asking = false; setTimeout(() => done(got), 30); } }); }));
function floating(on) {
  if (!on) { if (mini) { remember('mini', mini); const w = mini; mini = null; held_ = null; said = asking = false; clearInterval(glide); clearInterval(eyes); w.webContents.send('mini:leave'); setTimeout(() => { if (!w.isDestroyed()) w.destroy(); }, 170); } main?.webContents.send('mini', false); return; } if (mini) { mini.showInactive(); return; }
  const was = bounds('mini'); if (was) spot.drawn = { wing: was.wing || 0, rise: was.rise || 0 }; const { x, y, width, height } = was ? spot.beside(was, area(was)) : spot.first(screen.getPrimaryDisplay().workArea), b = { x, y, width, height }; const w = mini = new BrowserWindow({ ...b, frame: false, transparent: true, resizable: false, maximizable: false, minimizable: false, fullscreenable: false, skipTaskbar: true, alwaysOnTop: true, hasShadow: false, show: false, webPreferences: web }); unseen(w);
  w.setAlwaysOnTop(true, 'screen-saver'); w.setVisibleOnAllWorkspaces(true, { visibleOnFullScreen: true }); guard(w); w.loadURL(ORIGIN + '/mini.html'); w.once('ready-to-show', () => { if (mini !== w) return; w.showInactive(); watch(); main?.webContents.send('mini', true); }); w.on('closed', () => { if (mini !== w) return; mini = null; main?.webContents.send('mini', false); });
}
ipcMain.on('window:do', (_, what) => { if (!main) return; ({ min: () => main.minimize(), max: () => main.isMaximized() ? main.unmaximize() : main.maximize(), close: () => main.close(), full: () => main.setFullScreen(!main.isFullScreen()), show, quit: () => { quitting = true; app.quit(); } })[what]?.(); });
ipcMain.on('mini:show', (_, on) => floating(on)); ipcMain.on('mini:state', (_, s) => mini?.webContents.send('state', s)); ipcMain.on('mini:ready', () => { side(); main?.webContents.send('mini', true); }); ipcMain.on('mini:do', (_, what) => { if (['show', 'end', 'look'].includes(what)) { show(); floating(false); } if (what !== 'show') main?.webContents.send('do', what); });

// MARK: tray, taskbar, keys, messages

const dot = n => nativeImage.createFromPath(path.join(UI, n));
// MARK: the app's own picture, as he chose it: on the window, in the tray, in the taskbar and on the shortcuts.
const DRESSES = ['bronze', 'ink', 'paper', 'plum', 'night', 'pine', 'wine', 'sand'], chosen = text => { try { const d = JSON.parse(text).appIcon; return DRESSES.includes(d) ? d : 'bronze'; } catch { return 'bronze'; } }; let dress = null;
/** Windows reads the picture of a shortcut by itself, and it cannot look into the packed program: so the picture lies beside his files. */
function pictureOf(d) { const to = file('icon', d + '.ico'); try { const b = fs.readFileSync(path.join(UI, 'dress', d + '.ico')); if (!fs.existsSync(to) || !fs.readFileSync(to).equals(b)) { fs.mkdirSync(path.dirname(to), { recursive: true }); fs.writeFileSync(to, b); } return to; } catch { return path.join(UI, 'dress', d + '.ico'); } }
function wear(d) {
  if (d === dress) return; dress = d; const ico = pictureOf(d), here = process.platform === 'win32' ? ico : path.join(UI, 'dress', d + '.png');
  try { main?.setIcon(here); tray?.setImage(process.platform === 'win32' ? ico : dot('tray.png')); if (app.isPackaged) main?.setAppDetails({ appId: ID, appIconPath: ico, appIconIndex: 0, relaunchCommand: `"${process.execPath}"`, relaunchDisplayName: 'Trace' }); } catch { /* the old picture stays */ }
  if (process.platform === 'win32' && (app.isPackaged || testing)) setTimeout(() => shortcuts(ico), testing ? 0 : 400);
}
/** Only shortcuts that open this very program are touched, and only their picture. */
function shortcuts(ico) {
  const start = path.join(app.getPath('appData'), 'Microsoft'), at = testing ? [file('links')] : [path.join(start, 'Windows/Start Menu/Programs'), app.getPath('desktop'), path.join(start, 'Internet Explorer/Quick Launch/User Pinned/TaskBar')];
  for (const d of at) { let l = []; try { l = fs.readdirSync(d).filter(n => /\.lnk$/i.test(n)); } catch { continue; } for (const n of l) try { const f = path.join(d, n), k = shell.readShortcutLink(f); if (path.resolve(k.target).toLowerCase() !== process.execPath.toLowerCase() || /--/.test(k.args ?? '') || k.icon === ico) continue; shell.writeShortcutLink(f, 'update', { target: k.target, icon: ico, iconIndex: 0, appUserModelId: ID }); } catch { /* somebody else's, or locked */ } }
}

/** What the taskbar, the tray and the lid of the laptop should know about the session. */
ipcMain.on('state', (_, s) => {
  state = s; if (main && !main.isDestroyed()) { main.setTitle(s.title || 'Trace'); main.setProgressBar(s.session ? Math.max(0.01, Math.min(1, s.progress ?? 0)) : -1, { mode: s.over ? 'error' : s.paused ? 'paused' : 'normal' }); main.setThumbarButtons?.(s.session ? [{ tooltip: s.words.toggle, icon: dot(s.paused ? 'bar-play.png' : 'bar-pause.png'), click: () => main.webContents.send('do', 'toggle') }, ...(s.slides ? [{ tooltip: s.words.next, icon: dot('bar-next.png'), click: () => main.webContents.send('do', 'next') }] : []), { tooltip: s.words.end, icon: dot('bar-end.png'), click: () => { show(); main.webContents.send('do', 'end'); } }] : []); }
  if (s.awake && blocker === null) blocker = powerSaveBlocker.start('prevent-display-sleep'); else if (!s.awake && blocker !== null) { powerSaveBlocker.stop(blocker); blocker = null; } menu(); tasks();
});
/** The list on the button in the taskbar (the other button of the mouse): one touch, and it begins. */
let taskMark = ''; function tasks() {
  if (process.platform !== 'win32' || !state.tasks) return; const l = state.session ? state.tasks.filter(x => x[0] === 'coffee') : state.tasks, mark = JSON.stringify([l, dress]); if (mark === taskMark) return; taskMark = mark; const all = l.map(([k, title]) => ({ program: process.execPath, arguments: `--do=${k}`, title, description: title, iconPath: file('icon', (dress ?? 'bronze') + '.ico'), iconIndex: 0 }));
  if (testing) global.sp.tasks = all; else if (app.isPackaged) try { app.setUserTasks(all); } catch { /* the taskbar does without */ }
}
let menuMark = ''; function menu() {
  if (!tray) return; tray.setToolTip(state.title || 'Trace'); const w = state.words; if (!w) return; const mark = JSON.stringify([!!state.session, !!state.paused, !!state.slides, !!state.cards, state.tasks, w]); if (mark === menuMark) return; menuMark = mark; const go = k => () => main?.webContents.send('do', k);
  tray.setContextMenu(Menu.buildFromTemplate([{ label: w.open, click: show, }, { type: 'separator' }, ...(state.session ? [{ label: w.toggle, click: go('toggle') }, ...(state.slides ? [{ label: w.next, click: go('next') }] : []), { label: w.mini, click: () => floating(!mini) }, { label: w.end, click: () => { show(); go('end')(); } }] : [{ label: w.start, click: () => { show(); go('new')(); } }, ...(state.tasks ?? []).filter(x => x[0] !== 'coffee').map(([k, label]) => ({ label, click: () => cards.touch(k) }))]), { type: 'separator' }, { label: w.coffee, click: () => cards.touch('coffee', true) }, { label: w.cards, type: 'checkbox', checked: !!state.cards, click: () => cards.touch('cards') }, { type: 'separator' }, { label: w.quit, click: () => { quitting = true; app.quit(); } }]));
}
ipcMain.handle('keys', (_, map) => { globalShortcut.unregisterAll(); const bad = []; for (const [what, k] of Object.entries(map)) { if (!k) continue; let ok = false; try { ok = globalShortcut.register(k, () => { if (what === 'mini') floating(!mini); else if (what === 'end') { show(); main?.webContents.send('do', 'end'); } else main?.webContents.send('do', what); }); } catch { ok = false; } if (!ok) bad.push(what); } return bad; });
/** What drops down from the edge of the screen: the app's own panes of glass, in a window of their own above everything, also above a lecture that fills the screen. A bell stays there until he has seen it; it goes when he is back in the app. If that window cannot be had, Windows says it. */
const told = new Map(); let tells = 0, note = null, noteReady = false, notes = [];
ipcMain.on('tell', (_, m) => {
  const id = ++tells, answer = go => { told.delete(id); if (!go?.quiet) show(); if (go) main?.webContents.send('go', go); }; if (testing) global.sp.told.push({ ...m, look: undefined, answer });
  told.set(id, { m, answer, bell: m.bell }); while (told.size > 40) told.delete(told.keys().next().value); notes.push({ id, title: String(m.title), text: String(m.body ?? ''), buttons: (m.buttons ?? []).map(b => ({ text: String(b.text) })), picture: m.picture ?? null, stays: !!m.stays, bell: !!m.bell, look: m.look }); outside();
});
function outside() {
  if (note && !note.isDestroyed()) { if (noteReady) { const { x, y, width } = screen.getDisplayNearestPoint(screen.getCursorScreenPoint()).workArea; note.setBounds({ x: x + width - 452, y, width: 452, height: 620 }); for (const x of notes.splice(0)) note.webContents.send('note', x); note.showInactive(); } return; }
  const { x, y, width } = screen.getDisplayNearestPoint(screen.getCursorScreenPoint()).workArea; noteReady = false;
  const w = note = new BrowserWindow({ x: x + width - 452, y, width: 452, height: 620, frame: false, transparent: true, resizable: false, maximizable: false, minimizable: false, fullscreenable: false, focusable: false, skipTaskbar: true, alwaysOnTop: true, hasShadow: false, show: false, webPreferences: web }); unseen(w);
  w.setAlwaysOnTop(true, 'screen-saver'); w.setVisibleOnAllWorkspaces(true, { visibleOnFullScreen: true }); w.setIgnoreMouseEvents(true, { forward: true }); guard(w); w.webContents.on('did-fail-load', () => { w.destroy(); byWindows(); }); w.webContents.on('render-process-gone', () => { w.destroy(); byWindows(); }); w.on('closed', () => { if (note === w) { note = null; noteReady = false; } }); w.loadURL(ORIGIN + '/note.html');
}
ipcMain.on('note:ready', () => { noteReady = true; outside(); }); ipcMain.on('note:held', (_, v) => { if (note && !quiet) note.setIgnoreMouseEvents(!v, { forward: true }); }); ipcMain.on('note:over', () => { if (note && !note.isDestroyed() && !notes.length) { const w = note; note = null; noteReady = false; w.destroy(); } });
ipcMain.on('note:tap', (_, id, i) => { const x = told.get(id); if (x) x.answer(i === null ? x.m.go : x.m.buttons?.[i]?.go ?? x.m.go); });
/** The old way, for a laptop on which the window does not come. */
function byWindows() {
  if (quiet || !Notification.isSupported()) { notes = []; return; } for (const x of notes.splice(0)) { const y = told.get(x.id); if (!y) continue; const n = new Notification({ title: x.title, body: x.text, silent: true, icon: x.picture ? nativeImage.createFromDataURL(x.picture) : path.join(UI, 'dress', (dress ?? 'bronze') + '.png') }); y.n = n; n.on('click', () => y.answer(y.m.go)); n.show(); }
}
function hush() { notes = notes.filter(x => !x.bell); for (const [id, x] of told) if (x.bell) { told.delete(id); x.n?.close(); } if (note && !note.isDestroyed()) note.webContents.send('note:hush'); }
ipcMain.on('flash', () => { if (main && !main.isFocused()) main.flashFrame(true); });
ipcMain.on('login', (_, on) => { if (process.platform === 'win32' && app.isPackaged) app.setLoginItemSettings({ openAtLogin: on, args: ['--hidden'] }); });

// MARK: his files

ipcMain.handle('file:open', async (_, f) => { if (!/\.(pdf|pptx?|docx?)$/i.test(f) || !fs.existsSync(f)) return false; return !(await shell.openPath(f)); });
ipcMain.handle('file:bytes', (_, f) => { if (!/\.(pdf|pptx)$/i.test(f)) return null; try { return fs.statSync(f).size < 4e8 ? fs.readFileSync(f) : null; } catch { return null; } });
/** A timetable, in any form he gets it in. */
const TIMETABLE = ['docx', 'xlsx', 'pdf', 'png', 'jpg', 'jpeg', 'webp', 'bmp', 'gif', 'csv', 'tsv', 'txt', 'json', 'doc'];
ipcMain.handle('file:timetable', (_, f) => { if (!TIMETABLE.includes(path.extname(f).slice(1).toLowerCase())) return null; try { return fs.statSync(f).size < 8e7 ? fs.readFileSync(f) : null; } catch { return null; } });
ipcMain.handle('file:choose', async (_, kind) => { if (testing) try { return JSON.parse(fs.readFileSync(file('saved', 'chosen.json'), 'utf8')); } catch { /* the window, then */ } const r = await dialog.showOpenDialog(main, { properties: kind === 'study' ? ['openFile', 'multiSelections'] : ['openFile'], filters: kind === 'study' ? [{ name: 'PDF, PowerPoint', extensions: ['pdf', 'pptx'] }] : kind === 'picture' ? [{ name: 'Pictures', extensions: ['jpg', 'jpeg', 'png', 'webp', 'avif', 'bmp'] }] : kind === 'timetable' ? [{ name: 'Word, Excel, PDF, pictures', extensions: TIMETABLE }] : kind === 'world' ? [{ name: 'Pictures and films', extensions: ['jpg', 'jpeg', 'png', 'webp', 'avif', 'bmp', 'mp4', 'webm', 'mov', 'm4v', 'gif'] }] : [{ name: 'Trace', extensions: ['json'] }] }); return r.canceled ? [] : r.filePaths; });
ipcMain.handle('file:picture', (_, f) => { if (!/\.(jpe?g|png|webp|avif|bmp)$/i.test(f)) return null; try { return fs.readFileSync(f); } catch { return null; } });
ipcMain.handle('file:json', (_, f) => { if (!/\.json$/i.test(f)) return null; try { return fs.statSync(f).size < 6e7 ? fs.readFileSync(f, 'utf8') : null; } catch { return null; } });
ipcMain.handle('file:save', async (_, name, bytes) => { const clean = String(name).replace(/[<>:"/\\|?*\u0000-\u001f]/g, ' ').slice(0, 120), to = testing ? file('saved', clean) : (await dialog.showSaveDialog(main, { defaultPath: path.join(app.getPath('downloads'), clean) })).filePath; if (!to) return null; fs.mkdirSync(path.dirname(to), { recursive: true }); fs.writeFileSync(to, Buffer.from(bytes)); if (!testing) shell.showItemInFolder(to); return to; });
ipcMain.handle('library:data', (_, text) => { library = text; });

// MARK: what the pages may load

protocol.registerSchemesAsPrivileged([{ scheme: 'app', privileges: { standard: true, secure: true, supportFetchAPI: true, stream: true, codeCache: true } }]);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.jpg': 'image/jpeg', '.png': 'image/png', '.webp': 'image/webp', '.svg': 'image/svg+xml', '.ttf': 'font/ttf', '.woff2': 'font/woff2', '.wav': 'audio/wav', '.m4a': 'audio/mp4', '.shader': 'text/plain', '.mjs': 'text/javascript' };
const CSP = "default-src 'self'; script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' blob:; connect-src 'self' blob: data:; font-src 'self'; frame-src 'self'; worker-src 'self' blob:; object-src 'none'; base-uri 'none'";
function serve(request) {
  const u = new URL(request.url), p = decodeURIComponent(u.pathname); if (p.includes('..') || p.includes('\\')) return new Response('', { status: 400 }); const head = f => ({ 'Content-Type': TYPES[path.extname(f).toLowerCase()] ?? 'application/octet-stream', 'Content-Security-Policy': CSP, 'Cache-Control': 'no-cache' });
  if (p.startsWith('/mine/') && FILM.test(p.slice(6))) return film(request, p.slice(6));
  // the library is the same page as on the iPad. It is told whom to talk to, and gets his own covers and books first.
  if (p === '/library/data.json') return new Response(library, { headers: head('x.json') });
  if (p === '/library/index.html') return new Response(read(path.join(UI, 'library', 'index.html')).replace('<head>', '<head><script>window.SPHost=parent.SPHost</script>'), { headers: head('x.html') });
  // so is the kingdom
  if (p === '/realm/index.html') return new Response(read(path.join(UI, 'realm', 'index.html')).replace('<head>', '<head><script>window.SPHost=parent.RealmHost</script>'), { headers: head('x.html') });
  const tries = []; for (const [at, folder] of [['/library/covers/', 'covers'], ['/library/books/', 'books'], ['/mine/', 'mine']]) if (p.startsWith(at) && safe(p.slice(at.length))) tries.push(file(folder, p.slice(at.length))); if (p.startsWith('/library/fonts/')) tries.push(path.join(UI, 'library', 'fonts', path.basename(p)), path.join(UI, 'fonts', path.basename(p))); for (const k of ['art', 'worlds']) if (p.startsWith(`/library/${k}/`)) tries.push(path.join(UI, k, p.slice(`/library/${k}/`.length))); tries.push(path.join(UI, p));
  for (const f of tries) if (f.startsWith(UI) || f.startsWith(home)) try { return new Response(fs.readFileSync(f), { headers: head(f) }); } catch { /* the next one */ } return new Response('', { status: 404 });
}

app.whenReady().then(() => {
  if (!alone || args.includes('--quit')) return;
  if (testing && process.platform === 'linux') safeStorage.setUsePlainTextEncryption(true);
  session.defaultSession.setSpellCheckerEnabled(false);
  // the pages may use the camera (to read the square on the iPad) and the clipboard (pictures of books), and nothing else
  const may = (what, url, kinds) => String(url).startsWith(ORIGIN) && (['clipboard-read', 'clipboard-sanitized-write', 'fullscreen'].includes(what) || (what === 'media' && !quiet && !(kinds ?? []).includes('audio'))); session.defaultSession.setPermissionRequestHandler((_, what, say, d) => say(may(what, d.requestingUrl, d.mediaTypes))); session.defaultSession.setPermissionCheckHandler((_, what, from, d) => may(what, from, d?.mediaType ? [d.mediaType] : []));
  protocol.handle('app', serve); Menu.setApplicationMenu(null); nativeTheme.themeSource = 'dark'; open(); cards.watch(); try { tray = new Tray(dot(process.platform === 'win32' ? 'tray.ico' : 'tray.png')); tray.on('click', show); menu(); } catch { tray = null; } wear(chosen(read(file('settings.json'))));
  // the lid was closed or the laptop slept: the clock of the session is told how long
  for (const [k, n] of [['suspend', 'sleep'], ['resume', 'wake'], ['lock-screen', 'lock'], ['unlock-screen', 'unlock']]) powerMonitor.on(k, () => main?.webContents.send('power', n)); powerMonitor.on('shutdown', () => { quitting = true; });
  // no key, no mouse: since when, and until when. What it means is for the session to say.
  if (!testing) { let since = null, shut = false, locked = false; const look = () => { const idle = powerMonitor.getSystemIdleTime(), at = Date.now() - idle * 1000; if (idle >= 60) since ??= at; else if (since !== null && !shut) { const was = { from: since, to: at, locked }; since = null; locked = false; if (was.to - was.from >= 300e3) main?.webContents.send('power', 'untouched', was); } };
    setInterval(look, 10e3); powerMonitor.on('lock-screen', () => { since ??= Date.now(); shut = locked = true; }); powerMonitor.on('unlock-screen', () => { shut = false; look(); }); }
});
app.on('before-quit', () => { quitting = true; hush(); }); app.on('will-quit', () => globalShortcut.unregisterAll()); app.on('window-all-closed', () => { if (testing || quitting || process.platform !== 'darwin') app.quit(); }); app.on('activate', show);
process.on('uncaughtException', e => { try { fs.appendFileSync(file('trouble.log'), `${new Date().toISOString()} ${e.stack}\n`); } catch { /* nothing more to do */ } });
if (testing) ipcMain.handle('told', (_, x) => { const l = global.sp.told; if (x) { const m = l[x.n]; m.answer(x.button === undefined ? m.go : m.buttons[x.button].go); } return l.map(({ answer, picture, ...m }) => ({ ...m, picture: picture?.length ?? 0 })); });
if (testing) ipcMain.handle('desk:told', (_, asked) => asked ? global.sp.asked([asked]) : { on: cards.on, laid: cards.laid, box: cards.win?.getBounds() ?? null, tasks: global.sp.tasks ?? [], helper: fs.existsSync(cards.helper) });
if (testing) ipcMain.handle('mini:held', () => !!held_); if (testing) global.sp = { cards, asked: l => { const a = askedOf(l); if (a) cards.touch(a, true); return a; }, told: [], file, show, floating, get main() { return main; }, get mini() { return mini; }, get state() { return state; }, pathToFileURL };
