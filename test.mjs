// Runs the whole tool against stand-ins for both helpers, in a small repository of its own.
import fs from 'node:fs'; import path from 'node:path'; import os from 'node:os'; import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
const src = process.argv[2], R = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'team kit ')), 'Slide Pace')
fs.mkdirSync(R + '/team/cards', { recursive: true }); fs.mkdirSync(R + '/private'); fs.copyFileSync(src, R + '/team/team.mjs')
fs.writeFileSync(R + '/private/never-public.txt', '# names\nDr Hidden\n')
const g = (...a) => { const r = spawnSync('git', a, { cwd: R + '/repo', encoding: 'utf8' }); if (r.status) throw Error(a + r.stderr); return r.stdout }
const w = (f, t) => { fs.mkdirSync(path.dirname(path.join(R, f)), { recursive: true }); fs.writeFileSync(path.join(R, f), t) }
w('repo/src/a.js', 'let a=1\n'); w('repo/src/b.js', 'let b=1\n'); w('repo/Realm/bench/x.js', '1\n'); w('repo/.gitignore', 'node_modules/\n'); w('repo/ملف عربي.md', 'x\n')
spawnSync('git', ['init', '-q', '-b', 'work'], { cwd: R + '/repo' }); g('config', 'user.name', 't'); g('config', 'user.email', 't@t'); g('config', 'core.autocrlf', 'false'); g('add', '-A'); g('commit', '-qm', 'one'); const START = g('rev-parse', 'HEAD').trim(); fs.writeFileSync(R + '/team/team.mjs', fs.readFileSync(src, 'utf8').replace(/const START = '[0-9a-f]{40}'/, `const START = '${START}'`))
w('repo/Realm/bench/node_modules/keep/index.js', 'keep')
// the stand-in obeys an instruction in the task text
w('stub.mjs', `import fs from 'node:fs'
const a=process.argv.slice(2)
if(a[0]==='login'){process.exit(0)} if(a[0]==='models'){console.log('gemini-4-carbon-low');process.exit(0)}
const o=a.indexOf('-o'),t=fs.readFileSync('.team-task.md','utf8').split('# Task')[1],say=s=>o>0?fs.writeFileSync(a[o+1],s):console.log(s)
if(process.env.MY_TOKEN||process.env.OPENAI_API_KEY){say('leak');process.exit(9)}
if(a.some(x=>x.includes('Read the file'))===false)process.exit(8)
if(t.includes('Sent back')){fs.writeFileSync('src/a.js','let a=3\\n');say('DONE again')}
else if(t.includes('GOOD')){fs.writeFileSync('src/a.js','let a=2\\n');fs.writeFileSync('src/new one.js','2\\n');say('DONE a, new')}
else if(t.includes('OUTSIDE')){fs.writeFileSync('src/b.js','9\\n');say('DONE')}
else if(t.includes('SECRET')){fs.writeFileSync('src/a.js','k="ghp_'+'a'.repeat(36)+'"\\n');say('DONE')}
else if(t.includes('NAME')){fs.writeFileSync('src/a.js','// dr hidden\\n');say('DONE')}
else if(t.includes('LIMIT')){console.log('You have hit your usage limit');process.exit(1)}
else if(t.includes('LOOP')){setInterval(()=>{},1e3);await new Promise(()=>{})}
else if(t.includes('READY')){const m=/tools\\/[\\w-]+\\.txt/.exec(t)[0];fs.mkdirSync('tools',{recursive:true});fs.writeFileSync(m,'ready');say('DONE')}
else if(t.includes('Create the file')){const m=/tools\\/[\\w-]+\\.txt/.exec(t)[0];fs.mkdirSync('tools',{recursive:true});fs.writeFileSync(m,'ready');say('DONE')}
else if(t.includes('LOOK')){say('it is fine. mentions rate limit')}
else if(t.includes('LINKED')){if(!fs.existsSync('Realm/bench/node_modules/keep/index.js'))process.exit(7);fs.writeFileSync('src/a.js','let a=5\\n');say('DONE')}
`)
const env = { ...process.env, TEAM_CODEX: R + '/stub.mjs', TEAM_AGY: R + '/stub.mjs', MY_TOKEN: 'x', OPENAI_API_KEY: 'y' }
const t = (...a) => { const r = spawnSync(process.execPath, [R + '/team/team.mjs', ...a], { encoding: 'utf8', env }); return { code: r.status, out: r.stdout + r.stderr } }
const card = (id, body, h = {}) => w(`team/cards/${id}.md`, '---\n' + Object.entries({ to: 'astra', owns: 'src/a.js, src/new*.js', ...h }).filter(([, v]) => v).map(([k, v]) => `${k}: ${v}`).join('\n') + `\n---\n${body}\n`)
let bad = 0, n = 0
const is = (name, ok, r) => { n++; if (!ok) { bad++; console.log('FAIL', name, r ? JSON.stringify(r) : '') } else console.log('ok  ', name) }
const keep = () => fs.existsSync(R + '/repo/Realm/bench/node_modules/keep/index.js')
let r
r = t('doctor'); is('doctor is happy', r.code === 0 && /Carbon is in the plan/.test(r.out), r)
card('good', 'GOOD', { check: 'node --check src/a.js' }); r = t('run', 'good'); is('good job is ready', /good: READY/.test(r.out) && /check passed/.test(r.out) && /new one\.js/.test(r.out), r)
is('main copy untouched', fs.readFileSync(R + '/repo/src/a.js', 'utf8') === 'let a=1\n')
is('task file not committed', !g('ls-tree', '-r', '--name-only', 'team/good').includes('.team-task'))
card('clash', 'GOOD', { to: 'carbon', owns: 'src/**' }); r = t('run', 'clash'); is('overlap refused', r.code === 1 && /still owns/.test(r.out), r)
r = t('run', 'good'); is('no double run', r.code === 1 && /already ran/.test(r.out), r)
r = t('again', 'good', 'make', 'it', '3'); is('sent back', /READY/.test(r.out), r)
r = t('merge', 'good'); is('merged', r.code === 0 && fs.readFileSync(R + '/repo/src/a.js', 'utf8') === 'let a=3\n', r)
is('tree gone, packages kept', !fs.existsSync(R + '/trees/good') && keep())
r = t('run', 'good'); is('finished name refused', r.code === 1, r)
card('linked', 'LINKED'); r = t('run', 'linked'); is('packages reachable', /READY/.test(r.out) && !/node_modules/.test(r.out), r)
r = t('drop', 'linked'); is('dropped, packages kept', r.code === 0 && keep() && !fs.existsSync(R + '/trees/linked'), r)
for (const [id, body, want] of [['outside', 'OUTSIDE', /does not own: src\/b\.js/], ['secret', 'SECRET', /looks private/], ['name', 'NAME', /never-public/]]) {
  card(id, body); r = t('run', id); is(id + ' caught', /PROBLEM/.test(r.out) && want.test(r.out), r); r = t('merge', id); is(id + ' cannot merge', r.code === 1); t('drop', id) }
card('limit', 'LIMIT', { to: 'carbon' }); r = t('run', 'limit'); is('limit named', /LIMIT/.test(r.out) && /usage limit/.test(r.out), r); t('drop', 'limit')
card('broken', 'GOOD', { check: 'node -e "process.exit(1)"' }); r = t('run', 'broken'); is('failed check stops it', /PROBLEM/.test(r.out) && /check failed/.test(r.out), r); t('drop', 'broken')
card('look', 'LOOK', { to: 'carbon', mode: 'read', owns: '' }); r = t('run', 'look'); is('reading job', /look: DONE/.test(r.out) && !fs.existsSync(R + '/trees/look'), r)
card('peek', 'OUTSIDE', { mode: 'read', owns: '' }); r = t('run', 'peek'); is('reader that writes is caught', /PROBLEM/.test(r.out), r); t('drop', 'peek')
for (const [id, owns] of [['wide', '**'], ['core', 'SlidePace/Resources/**'], ['core2', 'slidepace/resources/realm/REALM.js'], ['core3', '*/Resources/Realm/realm.js'], ['up', '../x.js'], ['abs', 'C:/x.js'], ['none', '']]) { card(id, 'GOOD', { owns }); r = t('run', id); is('card refused: ' + owns, r.code === 1 && /STOP/.test(r.out), r) }
r = t('run', '../../x'); is('odd name refused', r.code === 1, r)
// Duet: a second clone plays its part
spawnSync('git', ['init', '-q', '--bare', R + '/hub.git']); g('remote', 'add', 'origin', R + '/hub.git')
card('far', 'GOOD', { to: 'duet', owns: 'src/duet/**', check: 'node --check src/duet/z.js' }); r = t('run', 'far'); is('Duet gets a text', r.code === 0 && /for-duet-1\.txt/.test(r.out), r)
const brief = fs.readFileSync(R + '/team/runs/far/for-duet-1.txt', 'utf8'); is('text is complete', brief.includes('duet-far') && brief.includes(g('rev-parse', 'work').trim()) && !/Do not commit/.test(brief) && brief.includes('src/duet/**') && brief.includes('GOOD'))
r = t('take', 'far'); is('nothing to take yet', r.code === 1 && /not pushed/.test(r.out), r)
card('near', 'GOOD', { owns: 'src/duet/z.js' }); r = t('run', 'near'); is('Duet owns its files too', r.code === 1 && /still owns/.test(r.out), r)
const D = R + '/duet', d = (...a) => { const r = spawnSync('git', a, { cwd: D, encoding: 'utf8' }); if (r.status) throw Error(a + r.stderr) }
spawnSync('git', ['clone', '-q', '--branch', 'team-work', R + '/hub.git', D]); d('config', 'user.name', 'd'); d('config', 'user.email', 'd@d'); d('switch', '-q', '-c', 'duet-far')
w('duet/src/duet/z.js', 'let z=1\n'); w('duet/src/b.js', 'bad\n'); d('add', '-A'); d('commit', '-qm', 'z'); d('push', '-q', 'origin', 'duet-far')
r = t('take', 'far'); is('Duet outside its files is caught', /PROBLEM/.test(r.out) && /src\/b\.js/.test(r.out), r); is('and cannot merge', t('merge', 'far').code === 1)
r = t('again', 'far', 'leave', 'b.js'); is('sent back to Duet', r.code === 0 && /for-duet-2/.test(r.out), r)
w('duet/src/b.js', 'let b=1\n'); d('commit', '-qam', 'undo b'); d('push', '-q', 'origin', 'duet-far')
r = t('take', 'far'); is('Duet work is ready', /far: READY/.test(r.out) && /check passed/.test(r.out), r)
r = t('merge', 'far'); is('Duet work merged', r.code === 0 && fs.existsSync(R + '/repo/src/duet/z.js'), r)
w('repo/src/b.js', 'k="ghp_' + 'b'.repeat(36) + '"\n'); g('commit', '-qam', 'oops'); card('leak', 'GOOD', { to: 'duet', owns: 'src/q/**' })
r = t('run', 'leak'); is('private code is never sent up', r.code === 1 && /something private/.test(r.out), r); g('reset', '-q', '--hard', 'HEAD~1')
r = t('test'); is('live test passes', r.code === 0 && /team is ready/.test(r.out), r)
if (process.argv[3] === 'slow') { card('loop', 'LOOP', { timeout: '1' }); const at = Date.now(); r = t('run', 'loop'); is('endless job is ended', /stopped after 1 minutes/.test(r.out) && Date.now() - at < 90000, r); t('drop', 'loop') }
is('nothing left over', fs.readdirSync(R + '/trees').length === 0 && !g('branch').includes('team/'), g('branch'))
console.log(`${n - bad}/${n}`); process.exit(bad ? 1 : 0)
