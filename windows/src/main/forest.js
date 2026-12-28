// The way to Forest: its own sign-in page in a window of its own, the pass it gives, and four questions to its server. The same way the iPad app and Forest's browser extension go.
// No password is ever seen here. The pass is locked by Windows to his account (forest.bin) and never leaves this process; the pages of the app only hear whether there is one.
import { BrowserWindow, ipcMain, net, safeStorage, session } from 'electron'; import fs from 'node:fs'; import crypto from 'node:crypto';

const CLIENT = '3b9313c6-71f4-4830-82f5-3b634f278a0f', BACK = 'https://kjacjjdnoddnpbbcjilcajfhhbdhkpgk.chromiumapp.org/', EXTENSION = 'chrome-extension://kjacjjdnoddnpbbcjilcajfhhbdhkpgk';

export function forest({ file, replace, testing, flag, parent }) {
  const auth = (testing && flag('forest-auth')) || 'https://auth.seekrtech.com', servers = { 'https://auth.seekrtech.com': 'https://c88fef96.forestapp.cc/api/v1', 'https://auth.upwardsware.com': 'https://forest-china.upwardsware.com/api/v1', ...(testing && flag('forest-auth') ? { [auth]: flag('forest-base') } : {}) };
  const at = file('forest.bin'), pass = () => { try { const o = JSON.parse(safeStorage.decryptString(fs.readFileSync(at))); return o?.refresh && servers[o.origin] ? o : null; } catch { return null; } }, keep = o => replace(at, safeStorage.encryptString(JSON.stringify(o))), forget = () => fs.rmSync(at, { force: true });
  const fail = e => Object.assign(new Error(e), { said: e });

  /** One question. Not net.fetch: with an origin of its own it asks the server for leave first, the way web pages do, and Forest does not answer that. */
  let own = null; const way = () => own ??= session.fromPartition('forest-way');
  const get = async (url, { method = 'GET', body, headers = {} } = {}, ms = 45e3) => {
    // Chromium sends a question again by itself when an old connection breaks under it, a tree too, and then there would be two. On a new connection it never does.
    if (method === 'POST') await way().closeAllConnections(); return new Promise((done, no) => {
    const q = net.request({ url, method, session: way(), credentials: 'omit', cache: 'no-store', redirect: 'follow' }), t = setTimeout(() => { q.abort(); no(fail('offline')); }, ms), lost = () => { clearTimeout(t); no(fail('offline')); }; for (const [k, v] of Object.entries({ 'Content-Type': 'application/json', Accept: 'application/json', ...headers })) q.setHeader(k, v);
    q.on('error', lost); q.on('response', r => { const l = []; r.on('data', d => l.push(d)); r.on('error', lost); r.on('aborted', lost); r.on('end', () => { clearTimeout(t); let j = null; try { j = JSON.parse(Buffer.concat(l).toString('utf8')); } catch { /* not every answer has words */ } done({ status: r.statusCode, body: j }); }); }); if (body) q.write(body); q.end();
  }); };
  async function tokens(origin, body) { if (!servers[origin]) throw fail('no'); const r = await get(origin + '/oauth/tokens', { method: 'POST', body: JSON.stringify(body) }); if ([400, 401, 403].includes(r.status)) throw fail('again'); if (r.status < 200 || r.status > 299 || !r.body?.access_token) throw fail('busy'); return r.body; }
  /** One at a time: two questions with an old pass must not both ask for a new one. */
  let renewing = null; const renew = () => renewing ??= (async () => { const p = pass(); if (!p) throw fail('again'); try { const t = await tokens(p.origin, { grant_type: 'refresh_token', refresh_token: p.refresh }); const n = { ...p, access: t.access_token, refresh: t.refresh_token ?? p.refresh }; keep(n); return n; } catch (e) { if (e.said === 'again') forget(); throw e; } })().finally(() => { renewing = null; });
  async function call(path, { method = 'GET', body } = {}) {
    let p = pass(); if (!p) throw fail('none'); const go = () => get(servers[p.origin] + '/' + path, { method, body, headers: { Origin: EXTENSION, Authorization: 'Bearer ' + p.access } });
    // the pass ran out, and Forest did nothing with the question: a new one, and once more
    let r = await go(); if (r.status === 401 || r.status === 403) { p = await renew(); r = await go(); }
    for (const wait of [2000, 6000]) if (method === 'GET' && (r.status === 429 || r.status >= 500)) { await new Promise(q => setTimeout(q, testing ? 20 : wait)); r = await go(); }
    if (r.status === 401 || r.status === 403) throw fail('no'); if (r.status < 200 || r.status > 299) throw fail('busy'); return r.body;
  }

  /** Forest's own page, in a window that keeps nothing: Apple, Google or email, as he does it everywhere. What comes back is a word that only this sign-in can use. */
  let win = null;
  function signIn({ lang = 'en', title = 'Forest' }) {
    if (win) { win.focus(); return Promise.resolve({ ok: false, error: 'open' }); } const letters = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~', verifier = Array.from({ length: 64 }, () => letters[crypto.randomInt(letters.length)]).join('');
    const u = new URL('/entry', auth); for (const [k, v] of Object.entries({ scope: '/', audience: 'seekrtech.forest', code_challenge_method: 'S256', code_challenge: crypto.createHash('sha256').update(verifier).digest('hex'), response_type: 'code', client_id: CLIENT, redirect_uri: BACK, platform: 'web', language: lang === 'ar' ? 'ar' : 'en', region: 'Unknown', variant: 'standalone' })) u.searchParams.set(k, v);
    return new Promise(done => {
      const box = session.fromPartition('forest-' + crypto.randomUUID()); box.setUserAgent(box.getUserAgent().replace(/ (?:Electron|SlidePace|slidepace)\/\S+/gi, '')); box.setPermissionRequestHandler((_, __, f) => f(false)); let over = false;
      const w = win = new BrowserWindow({ width: 560, height: 780, parent: parent() ?? undefined, modal: false, title, autoHideMenuBar: true, backgroundColor: '#ffffff', webPreferences: { session: box, sandbox: true, contextIsolation: true, nodeIntegration: false, spellcheck: false } }); w.setMenu(null);
      const end = async r => { if (over) return; over = true; if (!w.isDestroyed()) w.destroy(); win = null; box.clearStorageData().catch(() => {}); done(r); }, host = () => { try { const h = new URL(w.webContents.getURL()); if (!w.isDestroyed()) w.setTitle(`${h.protocol === 'https:' ? '🔒 ' : ''}${h.host}`); } catch { /* nothing there yet */ } };
      const answer = async url => {
        const q = new URL(url).searchParams, code = q.get('code'), origin = q.get('origin') || auth; w.hide(); if (q.get('sign_in_with_legacy')) return end({ ok: false, error: 'older' }); if (!code || !servers[origin]) return end({ ok: false, error: 'no' });
        try { const t = await tokens(origin, { grant_type: 'authorization_code', code, code_verifier: verifier }); if (!t.refresh_token) return end({ ok: false, error: 'no' }); keep({ access: t.access_token, refresh: t.refresh_token, origin, name: '' }); let me = null; try { me = await call('users/signin', { method: 'POST' }); } catch { /* the name is only for show */ } const name = String(me?.email ?? me?.name ?? ''); keep({ ...pass(), name }); end({ ok: true, name }); } catch (e) { end({ ok: false, error: e.said ?? 'no' }); }
      };
      const back = (e, url) => { if (String(url).startsWith(BACK)) { e.preventDefault(); answer(url); } else if (!/^https:\/\//.test(url) && !(testing && /^http:\/\/127\.0\.0\.1:/.test(url)) && !/^about:blank/.test(url)) e.preventDefault(); };
      w.webContents.on('will-navigate', back); w.webContents.on('will-redirect', back); w.webContents.on('did-navigate', host); w.on('page-title-updated', e => { e.preventDefault(); host(); }); w.webContents.setWindowOpenHandler(({ url }) => { if (/^https:\/\//.test(url)) w.loadURL(url); return { action: 'deny' }; }); w.on('closed', () => end({ ok: false, error: 'closed' })); w.loadURL(u.href).catch(() => { if (!over && !w.isDestroyed() && !w.webContents.getURL()) end({ ok: false, error: 'offline' }); });
    });
  }
  const safely = f => async (_, ...a) => { try { return { ok: true, body: await f(...a) }; } catch (e) { return { ok: false, error: e.said ?? 'busy' }; } };
  ipcMain.handle('forest:has', () => { const p = pass(); return { on: !!p, name: p?.name ?? '' }; }); ipcMain.handle('forest:in', (_, o) => signIn(o ?? {})); ipcMain.handle('forest:out', () => forget());
  ipcMain.handle('forest:tags', safely(() => call('tags'))); ipcMain.handle('forest:plants', safely(since => call('plants?from_date=' + encodeURIComponent(new Date(+since).toISOString()))));
  // only what a tree is made of goes out
  ipcMain.handle('forest:plant', safely(async p => { const r = await call('plants', { method: 'POST', body: JSON.stringify({ plant: { start_time: String(p.start_time), end_time: String(p.end_time), updated_at: String(p.updated_at), note: String(p.note).slice(0, 500), tag: +p.tag || 0, tree_type_gid: 114, is_success: true, trees: [{ is_dead: false, phase: 4, tree_type: 114 }] } }) }); return r?.id ?? r?.plant?.id ?? null; }));
}
