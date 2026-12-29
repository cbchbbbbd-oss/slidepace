// A stand-in for Forest: its sign-in page (Apple goes through another page first), passes that run out, tags and plants. It writes down every question.
import http from 'http'; import crypto from 'crypto';
export async function pretend() {
  const F = { log: [], plants: [], passes: new Set(), codes: new Map(), down: 0, refuse: false, tags: [{ tag_id: 1, title: 'pathology', deleted: false }, { tag_id: 2, title: 'Pharmacology', deleted: false }, { tag_id: 9, title: 'Physiology', deleted: true }], n: 0 };
  const srv = http.createServer((q, r) => {
    let body = ''; q.on('data', c => { body += c; }); q.on('end', () => {
      const u = new URL(q.url, F.url), p = u.searchParams, say = (code, o) => { r.writeHead(code, { 'Content-Type': 'application/json' }); r.end(JSON.stringify(o)); }, page = h => { r.writeHead(200, { 'Content-Type': 'text/html' }); r.end('<!doctype html><title>x</title><body style="font:28px sans-serif;padding:40px">' + h); }; F.log.push({ method: q.method, path: u.pathname, auth: q.headers.authorization, origin: q.headers.origin, cookie: q.headers.cookie, body });
      if (u.pathname === '/entry') return page(p.get('code_challenge')?.length === 64 && p.get('audience') === 'seekrtech.forest' && p.get('code_challenge_method') === 'S256' ? `<h1>Forest</h1><a id="apple" href="/apple${u.search}">Continue with Apple</a> <a id="no" href="${p.get('redirect_uri')}?error=denied">No</a>` : 'BAD'); if (u.pathname === '/apple') { const code = 'code-' + F.codes.size; F.codes.set(code, p.get('code_challenge')); return page(`<h1>Apple</h1><a id="use" href="${p.get('redirect_uri')}?code=${code}&origin=${F.url}">Continue</a>`); }
      if (F.down > 0) { F.down--; return say(503, {}); }
      if (u.pathname === '/oauth/tokens') { const b = JSON.parse(body); if (b.grant_type === 'authorization_code') { const w = F.codes.get(b.code); F.codes.delete(b.code); if (crypto.createHash('sha256').update(b.code_verifier).digest('hex') !== w) return say(400, {}); F.passes.add('pass-1'); return say(200, { access_token: 'pass-1', refresh_token: 'renew-1' }); } if (F.refuse || !/^renew-/.test(b.refresh_token)) return say(403, {}); const k = 'pass-' + (++F.n + 1); F.passes.add(k); return say(200, { access_token: k, refresh_token: 'renew-' + (F.n + 1) }); }
      if (!F.passes.has((q.headers.authorization ?? '').slice(7))) return say(401, {});
      if (u.pathname === '/api/v1/users/signin') return say(200, { id: 7, email: 'me@example.com' }); if (u.pathname === '/api/v1/tags') return say(200, { tags: F.tags }); if (u.pathname === '/api/v1/plants' && q.method === 'GET') { const from = Date.parse(p.get('from_date')); return say(200, F.plants.filter(x => Date.parse(x.start_time) >= from)); }
      if (u.pathname === '/api/v1/plants') { const x = { ...JSON.parse(body).plant, id: 1000 + F.plants.length }; F.plants.push(x); if (F.lose) { F.lose = false; return q.socket.destroy(); } return say(201, x); } say(404, {});
    });
  });
  await new Promise(ok => srv.listen(0, '127.0.0.1', ok)); F.url = 'http://127.0.0.1:' + srv.address().port; F.flags = ['--forest-auth=' + F.url, `--forest-base=${F.url}/api/v1`]; F.close = () => { srv.closeAllConnections?.(); srv.close(); }; F.posts = () => F.log.filter(x => x.method === 'POST' && x.path === '/api/v1/plants').length; return F;
}
