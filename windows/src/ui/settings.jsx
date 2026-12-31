// Settings, the way to the iPad, and the choice of a world.
import { useApp, Icon, Art, Btn, Round, Seg, Step, Field, Menu, Toggle, Sheet, useState, useEffect } from './kit.jsx'; import { credits } from '../shared.js'; import { MOTION, AIR, LIGHT, cardOf, colours } from './myworld.js'; import { t, f, Fmt, line, at, onto } from './core.js'; import { Head } from './pages.jsx'; import { sound, ALARMS, CALMS } from './sound.js'; import { Slider } from './minisheet.jsx'; import { HEAT } from '../model/records.js'; import { lang, isArabic } from '../model/lang.js';
import { Time } from './parts.jsx'; import { CARDS, DESK, deskOf } from './deskdata.js'; import { Board } from './deskwin.jsx';

const KEY = k => k ? k.replace('CommandOrControl', 'Ctrl').replaceAll('+', ' + ').replace('Right', '→').replace('Left', '←') : t('None');
const norm = s => String(s ?? '').toLowerCase().normalize('NFKD').replace(/[\u0300-\u036f\u064b-\u065f\u0670\u0640]/g, '').replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي');
const both = k => !k ? '' : `${k} ${lang.en[k] ?? ''} ${lang.ar[k] ?? ''}`;
const makeMatch = q => { const p = norm(q).trim().split(/\s+/).filter(Boolean); return p.length ? keys => { const h = norm(keys.map(both).join(' ')); return p.every(w => h.includes(w)); } : null; };

const Group = ({ title, foot, id, children }) => <div class="st-block" id={id}>{title && <h3 class="st-gh">{title}</h3>}<div class="st-group">{children}</div>{foot && <p class="st-foot">{foot}</p>}</div>;
const Row = ({ lead, inset, title, dir, children }) => <div class="st-row" style={inset ? { '--in': inset + 'px' } : undefined}>{lead}<span class="st-name" dir={dir}>{title}</span>{children}</div>;

/** The cards as they will lie there, and which of them. */
function DeskCards({ app }) {
  const d = { ...DESK, ...app.settings.desk }, flip = k => { const on = d.cards.includes(k), l = on ? d.cards.filter(x => x !== k) : [...d.cards, k]; if (l.length) app.set('desk', { ...d, cards: CARDS.map(x => x[0]).filter(x => l.includes(x)) }); };
  return <div class="st-desk"><div class="st-deskpick" role="group" aria-label={t('Which cards')}>{CARDS.map(([k, , name]) => <button type="button" key={k} class={d.cards.includes(k) ? 'on' : ''} aria-pressed={d.cards.includes(k)} onClick={() => flip(k)} id={'card-' + k}><i>{d.cards.includes(k) && <Icon n="check" s={11} w={3.4} />}</i>{t(name)}</button>)}</div><div class="st-deskview" inert aria-hidden="true"><Board s={{ ...deskOf(app), size: 0.8 }} /></div></div>;
}

/** The app's own picture in eight dresses; the first one is what it came with. */
const DRESSES = [['bronze', 'Brown and gold'], ['ink', 'Black and white'], ['paper', 'White and black'], ['plum', 'Plum and copper'], ['night', 'Navy and silver'], ['pine', 'Green and gold'], ['wine', 'Burgundy and rose'], ['sand', 'Sand and coffee']];
const KEY_LIST = [['toggle', 'Pause and go on'], ['next', 'Next slide'], ['mini', 'Small window']];
const keysOf = (app, match) => KEY_LIST.filter(([k, n]) => !match || match(['Shortcuts', 'Keys that work everywhere', 'They also work while a PDF or any other program is in front.', n, KEY(app.settings.keys[k]), app.badKeys?.includes(k) && 'Another program uses this one already.']));
function forestFlags(app, match) {
  const F = app.forest ?? {}, base = ['Forest', 'In Forest'];
  return [
    !match || match([...base, 'Connected', 'Not connected yet', F.name, 'Sign in to Forest', 'Look now', 'Disconnect', 'What you study on this laptop is planted in Forest at once, without opening the iPad.']),
    !!F.on && (!match || match([...base, 'Today in Forest', 'Planting…', 'Nothing studied on this laptop today yet.', 'Today %@ of %@ from this laptop are in Forest'])),
    !!F.on && (!match || match([...base, 'Plant as soon as I save', 'From ten minutes on. Shorter ones of a subject are planted together.'])),
  ];
}
function linkFlags(app, match) {
  const y = app.sync, base = ['Your iPad', 'Backup to Google Drive', 'Google Drive', 'iPad'], hasSaved = !!(y.token && !y.error && (y.ipad || y.last));
  return [
    !match || match([...base, 'Not reached', 'Connected through your Google Drive', 'Not connected yet', 'Show it to the camera', 'Look now', 'Everything you studied comes over, and what you study here goes back.']),
    hasSaved && (!match || match([...base, 'Last saved to Drive', "The iPad's last backup: %@", 'looked at %@'])),
    !!y.token && (!match || match([...base, 'Connection', 'Connect again', 'Disconnect'])),
  ];
}

/** The way to Forest, from this laptop itself. */
export function Forest_({ match = null, quiet = false } = {}) {
  const app = useApp(), F = app.forest ?? {}, S = app.settings, [here, there] = app.forestToday, wait = F.on ? app.forestJobs.length : 0, [open, setOpen] = useState(false), go = async () => { setOpen(true); await app.forestIn(); setOpen(false); };
  const [r0, r1, r2] = forestFlags(app, match); if (!r0 && !r1 && !r2) return null;
  const state = F.on ? line([t('Connected'), F.name]) : t('Not connected yet');
  const foot = <>{F.error && <><span class="warn">{app.forestWhy(F.error)}</span>{' '}</>}{F.on ? t('From ten minutes on. Shorter ones of a subject are planted together.') : t('What you study on this laptop is planted in Forest at once, without opening the iPad.')}{' '}{t("You sign in on Forest's own page, and your password is never seen here. The iPad looks into Forest first, so nothing is planted twice. Forest has no official link: this uses the way of its browser extension, and may stop when Forest changes it.")}</>;
  return <Group title={t('In Forest')} id="forest" foot={foot}>
    {r0 && <Row inset={50} lead={<Art name={F.on ? 'tree' : 'sprout'} s={22} style={{ filter: F.on ? undefined : 'grayscale(.7)' }} />} title={<span id="forestState">{state}</span>}>{F.on ? <div class="st-ctrl"><Btn small icon="again" disabled={!!F.busy} onClick={() => app.plantNow({ byHand: true })} id="forestNow">{wait ? f('Plant %@ now', Fmt.num(wait)) : t('Look now')}</Btn><Btn small onClick={() => app.forestOut()} id="forestOut">{t('Disconnect')}</Btn></div> : <Btn main={!quiet} small icon="tree" disabled={open} onClick={go} id="forestIn">{t('Sign in to Forest')}</Btn>}</Row>}
    {r1 && <Row title={t('Today in Forest')}><span class="st-val num">{F.busy ? t('Planting…') : here < 60 ? t('Nothing studied on this laptop today yet.') : f('%@ of %@', Fmt.duration(there), Fmt.duration(here))}</span></Row>}
    {r2 && <Row title={t('Plant as soon as I save')}><Toggle on={S.forestOn} onFlip={v => app.set('forestOn', v)} label={t('Plant as soon as I save')} id="set-forestOn" /></Row>}
  </Group>;
}

/** The way to the iPad: once linked, both tell each other what is new. */
export function Link_({ match = null, quiet = false } = {}) {
  const app = useApp(), y = app.sync, [r0, r1, r2] = linkFlags(app, match); if (!r0 && !r1 && !r2) return null;
  const state = y.token ? y.error ? t('Not reached') : t('Connected through your Google Drive') : t('Not connected yet');
  const saved = line([y.ipad && `${Fmt.date(y.ipad, { day: 'numeric', month: 'short' })}, ${at(y.ipad)}`, y.last && f('looked at %@', at(y.last))].filter(Boolean));
  const foot = <>{y.token && y.error && <><span class="warn">{app.why(y.error)}</span>{' '}</>}{!y.token && <>{t('Everything you studied comes over, and what you study here goes back.')}{' '}</>}{t('The laptop writes one file of its own beside the backup of the iPad. Neither ever writes over the other, and nothing you studied is ever deleted.')}</>;
  return <Group title={t('Backup to Google Drive')} id="link" foot={foot}>
    {r0 && <Row inset={46} lead={<Icon n={y.token ? y.error ? 'cloudbad' : 'cloud' : 'cloudoff'} s={18} style={{ color: y.error ? 'var(--warn)' : y.token ? 'var(--ok)' : 'var(--ink3)' }} />} title={state}>{y.token ? <Btn small icon="again" disabled={y.busy} onClick={() => app.look(true)} id="syncNow">{y.busy ? t('Looking') : t('Look now')}</Btn> : <Btn main={!quiet} small icon="video" onClick={() => app.open('pair')} id="pair">{t('Show it to the camera')}</Btn>}</Row>}
    {r1 && <Row title={t('Last saved to Drive')}><span class="st-val num">{saved}</span></Row>}
    {r2 && <Row title={t('Connection')}><div class="st-ctrl"><Btn small onClick={() => app.open('pair')} id="pairAgain">{t('Connect again')}</Btn><Btn small onClick={async () => { await window.pc.relay.forget(); Object.assign(app.sync, { url: '', token: false, error: null }); app.tell(); }} id="relayForget">{t('Disconnect')}</Btn></div></Row>}
  </Group>;
}

function Keys({ app, match = null }) {
  const [on, set] = useState(null), rows = keysOf(app, match);
  useEffect(() => { if (!on) return; const key = e => { e.preventDefault(); e.stopPropagation(); if (e.key === 'Escape') { set(null); return; } if (e.key === 'Backspace') { app.set('keys', { ...app.settings.keys, [on]: '' }); set(null); return; } if (['Control', 'Alt', 'Shift', 'Meta'].includes(e.key)) return; const mods = [e.ctrlKey && 'CommandOrControl', e.altKey && 'Alt', e.shiftKey && 'Shift'].filter(Boolean), k = { ' ': 'Space', ArrowRight: 'Right', ArrowLeft: 'Left', ArrowUp: 'Up', ArrowDown: 'Down' }[e.key] ?? (/^F\d+$/.test(e.key) ? e.key : e.code.startsWith('Key') ? e.code.slice(3) : e.code.startsWith('Digit') ? e.code.slice(5) : null); if (!k || (!mods.length && !/^F\d+$/.test(k))) return; app.set('keys', { ...app.settings.keys, [on]: [...mods, k].join('+') }); set(null); }; addEventListener('keydown', key, true); return () => removeEventListener('keydown', key, true); }, [on]);
  if (!rows.length) return null;
  return <Group title={t('Keys that work everywhere')} id="keys" foot={t('They also work while a PDF or any other program is in front.')}>{rows.map(([k, n]) => <Row key={k} title={t(n)}><div class="st-ctrl">{app.badKeys?.includes(k) && <span class="st-warn"><Icon n="alert" s={14} />{t('Another program uses this one already.')}</span>}<button type="button" class={'chip num ' + (on === k ? 'on' : '')} id={'key-' + k} onClick={() => set(on === k ? null : k)}>{on === k ? t('Press the new keys') : KEY(app.settings.keys[k])}</button></div></Row>)}</Group>;
}

const SECTIONS = [
  ['look', 'Look', 'sun', 0],
  ['study', 'While you study', 'timer', 0],
  ['goals', 'Goals', 'list', 0],
  ['library', 'The library', 'library', 0],
  ['keys', 'Shortcuts', 'keys', 0],
  ['link', 'Your iPad', 'cloud', 1],
  ['forest', 'Forest', 'tree', 0],
  ['laptop', 'This laptop', 'tune', 0],
];

export function Settings() {
  const app = useApp(), S = app.settings, set = (k, v) => app.set(k, v), away = app.store.subjects.filter(s => s.archived);
  const [sec, setSec] = useState(typeof app.at === 'string' ? app.at : 'look'), [q, setQ] = useState(''), match = makeMatch(q), searching = !!match;
  const choose = (k, items, w = 180) => <Menu cls="pick" style={{ minWidth: w }} id={'set-' + k} label={k} items={items.map(([v, n]) => ({ title: n, on: S[k] === v, act: () => set(k, v) }))}><span class="grow">{items.find(i => i[0] === S[k])?.[1] ?? S[k]}</span><Icon n="down" s={14} /></Menu>;
  const tog = k => <Toggle on={S[k]} onFlip={v => set(k, v)} label={k} id={'set-' + k} />;
  const worldName = app.themes.find(x => x.id === S.theme)?.name ?? '';

  const build = (secTitle, groups) => groups.map(g => {
    if (!g) return null;
    const rows = g.rows.filter(r => r && (!match || match([secTitle, g.key, r.key, ...(r.words ?? [])])));
    return rows.length ? <Group key={g.key} title={t(g.key)} foot={g.foot}>{rows.map(r => r.el)}</Group> : null;
  }).filter(Boolean);

  const views = {
    look: build('Look', [
      {
        key: 'Living world',
        foot: t('A background that rests is kind to the battery.'),
        rows: [
          { key: 'World', words: ['Worlds', 'Appearance', 'Theme', worldName, app.theme.world], el: <Row key="world" title={t('World')}><Btn small onClick={() => app.go('worlds')} id="chooseWorld">{t(worldName)}<Icon n="right" s={14} /></Btn></Row> },
          { key: 'Moving backgrounds', words: ['Animation'], el: <Row key="worldOn" title={t('Moving backgrounds')}>{tog('worldOn')}</Row> },
          { key: 'Let them rest when nothing happens', words: ['Kind to the battery.'], el: <Row key="worldRests" title={t('Let them rest when nothing happens')}>{tog('worldRests')}</Row> },
          S.worldOn && { key: 'Movement', words: ['Calm', 'Normal', 'Epic'], el: <Row key="worldMotion" title={t('Movement')}><div class="st-seg-m"><Seg items={[['calm', t('Calm')], ['normal', t('Normal')], ['epic', t('Epic')]]} value={S.worldMotion} onPick={v => set('worldMotion', v)} id="worldMotion" /></div></Row> },
          { key: 'The study page', words: ['Journeys', 'Night sky', 'The dial', 'Where to?'], el: <Row key="studyLook" title={t('The study page')}><Btn small icon="compass" onClick={() => app.open('road')} id="openRoads">{t({ road: 'Journeys', sky: 'Night sky', dial: 'The dial' }[S.studyLook] ?? 'Journeys')}</Btn></Row> },
          S.worldOn && { key: 'While studying too', el: <Row key="worldInSession" title={t('While studying too')}>{tog('worldInSession')}</Row> },
          S.worldOn && { key: "Grows with today's hours", el: <Row key="worldGrows" title={t("Grows with today's hours")}>{tog('worldGrows')}</Row> },
        ],
      },
      {
        key: 'App icon', foot: t('In the taskbar, on the desktop and beside the clock.'),
        rows: [
          { key: 'App icon', words: ['Icon', 'Trace', ...DRESSES.map(d => d[1])], el: <div key="appIcon" class="st-icons" id="appIcon" role="radiogroup" aria-label={t('App icon')}>{DRESSES.map(([k, n]) => <button type="button" key={k} id={'icon-' + k} role="radio" aria-checked={S.appIcon === k} class={S.appIcon === k ? 'on' : ''} onClick={() => set('appIcon', k)}><img src={`dress/${k}.png`} alt="" draggable={false} /><span>{t(n)}</span></button>)}</div> },
        ],
      },
      {
        key: 'Style',
        rows: [
          { key: 'Little pictures', words: ['Automatic', 'Painted', 'Pixel', 'Icon style'], el: <Row key="artStyle" title={t('Little pictures')}><div class="st-seg-l"><Seg items={[['automatic', t('Automatic')], ['painted', t('Painted')], ['pixel', t('Pixel')]]} value={S.artStyle} onPick={v => set('artStyle', v)} id="artStyle" /></div></Row> },
          { key: 'Colour of the year', words: ['Of the world', 'Heatmap'], el: <Row key="heatColor" title={t('Colour of the year')}><div class="st-swatches">{['', ...HEAT.slice(0, 6)].map((c, i) => { const hex = c || app.theme.heat, on = S.heatColor === c; return <button type="button" key={i} aria-label={c || t('Of the world')} title={c || t('Of the world')} aria-pressed={on} id={'heat-' + i} class={'st-swatch' + (on ? ' on' : '')} onClick={() => set('heatColor', c)} style={{ background: hex, color: onto(hex) }}>{on && <Icon n="check" s={13} w={2.6} />}</button>; })}</div></Row> },
          { key: 'Language', words: ['English', 'العربية', 'Arabic'], el: <Row key="language" title={t('Language')}><div class="st-seg-s"><Seg items={[['en', 'English'], ['ar', 'العربية']]} value={S.language} onPick={v => set('language', v)} id="language" /></div></Row> },
        ],
      },
    ]),
    study: build('While you study', [
      {
        key: 'Notices',
        foot: { all: t('What you win, what was saved, and the bell.'), few: t('Only the bell and answers to what you press. What you win waits on its page.'), none: t('Nothing drops down any more. The bell still rings, and what you win stands on its page.') }[S.notices],
        rows: [
          { key: 'What drops down at the top', words: ['Notices', 'All', 'Only what matters', 'Off', 'Achievement unlocked'], el: <Row key="notices" title={t('What drops down at the top')}><Seg items={[['all', t('All')], ['few', t('Only what matters')], ['none', t('Off')]]} value={S.notices} onPick={v => set('notices', v)} id="set-notices" /></Row> },
        ],
      },
      {
        key: 'Sound',
        foot: t('On this laptop. Choose one to hear it.'),
        rows: [
          { key: 'When the time is up', words: ['Bell', 'Silent', 'On this laptop. Choose one to hear it.', ...ALARMS.map(x => x[1])], el: <Row key="alarm" title={t('When the time is up')}><div class="st-ctrl"><Menu cls="pick" style={{ minWidth: 180 }} id="set-alarm" label={t('When the time is up')} items={ALARMS.map(([k, n]) => ({ title: t(n), icon: k === 'none' ? 'belloff' : 'bell', on: S.alarm === k, id: 'alarm-' + k, act: () => { set('alarm', k); sound.stop(); sound.ring(k, S.alarmVolume / 100); } }))}><span class="grow">{t(ALARMS.find(x => x[0] === S.alarm)?.[1] ?? 'Marimba')}</span><Icon n="down" s={14} /></Menu>{S.alarm !== 'none' && <Round icon="play" cls="s28" s={12} label={t('Listen')} id="alarmListen" onClick={() => sound.ring(S.alarm, S.alarmVolume / 100)} />}</div></Row> },
          S.alarm !== 'none' && { key: 'How loud', words: ['Sound'], el: <Row key="alarmVolume" title={t('How loud')}><div class="st-slider"><Slider value={S.alarmVolume} min={10} onInput={v => set('alarmVolume', v)} id="alarmVolume" label={t('How loud')} /></div></Row> },
          { key: 'Calm sounds', words: CALMS.map(x => x[1]), el: <Row key="calmSound" title={t('Calm sounds')} sub={t('Quietly under your study, softer in a break.')}>{choose('calmSound', CALMS.map(([k, n]) => [k, t(n)]), 180)}</Row> },
          S.calmSound !== 'none' && { key: 'How loud the calm sound is', words: ['Sound'], el: <Row key="calmVolume" title={t('How loud the calm sound is')}><div class="st-slider"><Slider value={S.calmVolume} min={5} onInput={v => set('calmVolume', v)} id="calmVolume" label={t('How loud the calm sound is')} /></div></Row> },
          { key: 'Slide over time', words: ['How often it reminds you again.', 'Only once'], el: <Row key="repeatSeconds" title={t('Slide over time')}>{choose('repeatSeconds', [[0, t('Only once')], [15, f('Every %@', Fmt.clock(15))], [30, f('Every %@', Fmt.clock(30))], [60, f('Every %@', Fmt.clock(60))]])}</Row> },
        ],
      },
      {
        key: 'The small window',
        foot: `${t('It stays above your PDF, with the time and the buttons.')} ${t('See-through, a pill, a ring, a bar and more. The time can be hidden.')}`,
        rows: [
          { key: 'Small window when you leave the app', words: ['It stays above your PDF, with the time and the buttons.', 'Float timer'], el: <Row key="miniOnLeave" title={t('Small window when you leave the app')}>{tog('miniOnLeave')}</Row> },
          { key: 'How the small window looks', words: ['See-through, a pill, a ring, a bar and more. The time can be hidden.', 'Choose'], el: <Row key="chooseMini" title={t('How the small window looks')}><Btn small onClick={() => app.open('mini')} id="chooseMini">{t('Choose')}<Icon n="right" s={14} /></Btn></Row> },
        ],
      },
      {
        key: 'Stops',
        rows: [
          { key: 'Ask me what a stop was', words: ['Never'], el: <Row key="askAfter" title={t('Ask me what a stop was')}>{choose('askAfterMinutes', [[1, f('Stops of %@ or more', Fmt.duration(60))], [3, f('Stops of %@ or more', Fmt.duration(180))], [5, f('Stops of %@ or more', Fmt.duration(300))], [10, f('Stops of %@ or more', Fmt.duration(600))], [0, t('Never')]], 216)}</Row> },
          { key: 'Call me back', words: ['Never'], el: <Row key="callBack" title={t('Call me back')}>{choose('callBackMinutes', [[5, f('After %@', Fmt.duration(300))], [10, f('After %@', Fmt.duration(600))], [15, f('After %@', Fmt.duration(900))], [20, f('After %@', Fmt.duration(1200))], [30, f('After %@', Fmt.duration(1800))], [0, t('Never')]])}</Row> },
          { key: 'Ask when I left the clock running', words: ['Never'], el: <Row key="awayMinutes" title={t('Ask when I left the clock running')} sub={t('When the laptop was locked, or no key was touched for that long.')}>{choose('awayMinutes', [...[10, 15, 20, 30, 45].map(m => [m, Fmt.duration(m * 60)]), [0, t('Never')]], 216)}</Row> },
          { key: 'Stop the clock when the laptop sleeps', el: <Row key="pausesOnSleep" title={t('Stop the clock when the laptop sleeps')}>{tog('pausesOnSleep')}</Row> },
          { key: 'Keep the screen on', words: ['Keep the screen awake'], el: <Row key="keepAwake" title={t('Keep the screen on')}>{tog('keepAwake')}</Row> },
        ],
      },
      {
        key: 'The kingdom',
        foot: t('Off: you hear of it only inside the kingdom.'),
        rows: [
          { key: 'Kingdom news outside the game', words: ['Off: you hear of it only inside the kingdom.', 'Your kingdom'], el: <Row key="realmNews" title={t('Kingdom news outside the game')}>{tog('realmNews')}</Row> },
        ],
      },
      (S.ownWays.length > 0 || S.ownReasons.length > 0) && {
        key: 'Your own words',
        foot: t('Yours. Taking one off the list changes nothing in your old sessions.'),
        rows: [
          ...S.ownWays.map(w => ({ key: w.name, words: ['A way of studying'], el: <Row key={'w-' + w.name} inset={44} lead={<Icon n="tag" s={16} style={{ color: 'var(--ink2)' }} />} title={w.name} dir="auto"><div class="st-ctrl"><span class="st-val">{t('A way of studying')}</span><Round icon="x" s={14} cls="s28 bare" label={f('Remove %@', w.name)} onClick={() => set('ownWays', S.ownWays.filter(x => x !== w))} /></div></Row> })),
          ...S.ownReasons.map(r => ({ key: r.name, words: [r.lost ? 'Lost time' : 'Needed time'], el: <Row key={'r-' + r.name} inset={44} lead={<Icon n={r.symbol} s={16} style={{ color: 'var(--ink2)' }} />} title={r.name} dir="auto"><div class="st-ctrl"><span class="st-val">{r.lost ? t('Lost time') : t('Needed time')}</span><Round icon="x" s={14} cls="s28 bare" label={f('Remove %@', r.name)} onClick={() => set('ownReasons', S.ownReasons.filter(x => x !== r))} /></div></Row> })),
        ],
      },
    ]),
    goals: build('Goals', [
      {
        key: 'Study time',
        foot: t('The least of a day. The timetable of the committee says which days have lectures. The hours of a week can be fixed on the first page.'),
        rows: [
          { key: 'Every day', words: ['Daily goal', 'A day without lectures', 'The least of a day'], el: <Row key="dailyGoal" title={t('A day without lectures')}><Step value={Fmt.duration(S.dailyGoalHours * 3600)} onMinus={() => set('dailyGoalHours', Math.max(1, S.dailyGoalHours - 1))} onPlus={() => set('dailyGoalHours', Math.min(16, S.dailyGoalHours + 1))} less={S.dailyGoalHours > 1} more={S.dailyGoalHours < 16} id="dailyGoal" w={46} /></Row> },
          { key: 'A day with lectures', words: ['Daily goal', 'The least of a day', 'Committee'], el: <Row key="classDay" title={t('A day with lectures')}><Step value={Fmt.duration(S.classDayHours * 3600)} onMinus={() => set('classDayHours', Math.max(1, S.classDayHours - 1))} onPlus={() => set('classDayHours', Math.min(16, S.classDayHours + 1))} less={S.classDayHours > 1} more={S.classDayHours < 16} id="classDay" w={46} /></Row> },
          { key: 'Every week', words: ['Weekly goal'], el: <Row key="weeklyGoal" title={t('Every week')}><Step value={Fmt.duration(S.weeklyGoalHours * 3600)} onMinus={() => set('weeklyGoalHours', Math.max(5, S.weeklyGoalHours - 5))} onPlus={() => set('weeklyGoalHours', Math.min(100, S.weeklyGoalHours + 5))} less={S.weeklyGoalHours > 5} more={S.weeklyGoalHours < 100} w={48} /></Row> },
          { key: 'Remind me in the evening', words: ['If something of the day is still left.'], el: <Row key="goalCall" title={t('Remind me in the evening')}><div class="st-ctrl">{S.goalCall && <Time value={S.goalCallAt} max={1439} onChange={v => v !== null && set('goalCallAt', v)} label={t('Remind me in the evening')} id="goalCallAt" />}{tog('goalCall')}</div></Row> },
        ],
      },
      {
        key: 'Plan',
        foot: t('Used until your own times are known.'),
        rows: [
          { key: 'A lecture usually takes', words: ['Used until your own times are known.'], el: <Row key="defaultLesson" title={t('A lecture usually takes')}><Step value={Fmt.duration(S.defaultLessonHours * 3600)} onMinus={() => set('defaultLessonHours', Math.max(0.5, S.defaultLessonHours - 0.5))} onPlus={() => set('defaultLessonHours', Math.min(12, S.defaultLessonHours + 0.5))} w={68} /></Row> },
          { key: 'The week begins on', words: ['Monday', 'Sunday', 'Saturday'], el: <Row key="weekStart" title={t('The week begins on')}>{choose('weekStart', [[2, t('Monday')], [1, t('Sunday')], [7, t('Saturday')]])}</Row> },
        ],
      },
    ]),
    library: build('The library', [
      {
        key: 'The shelf',
        foot: `${t('It is written on the first page of every book.')} ${t('Every month is a book. Give it a picture of your own.')}`,
        rows: [
          { key: 'Your name', words: ['It is written on the first page of every book.', S.ownerName], el: <Row key="ownerName" title={t('Your name')}><Field value={S.ownerName} onChange={v => set('ownerName', v.trim().slice(0, 40))} style={{ width: 200 }} id="ownerName" /></Row> },
          { key: 'Covers', words: ['Every month is a book. Give it a picture of your own.', 'See them'], el: <Row key="covers" title={t('Covers')}><Btn small onClick={() => app.go('covers')} id="settingsCovers">{t('See them')}<Icon n="right" s={14} /></Btn></Row> },
        ],
      },
      {
        key: 'Remind me',
        foot: t('Every Monday for the week that ended, and on the first of the month.'),
        rows: [
          { key: 'Tell me when a chapter is written', words: ['Every Monday for the week that ended, and on the first of the month.'], el: <Row key="reviewOn" title={t('Tell me when a chapter is written')}>{tog('reviewOn')}</Row> },
          S.reviewOn && { key: 'At', words: ['Tell me when a chapter is written', `${S.reviewHour}:00`], el: <Row key="reviewHour" title={t('At')}>{choose('reviewHour', Array.from({ length: 17 }, (_, i) => [i + 6, `${i + 6}:00`]), 116)}</Row> },
        ],
      },
    ]),
    keys: keysOf(app, match).length ? [<Keys key="keys" app={app} match={match} />] : [],
    link: linkFlags(app, match).some(Boolean) ? [<Link_ key="link" match={match} quiet={searching} />] : [],
    forest: forestFlags(app, match).some(Boolean) ? [<Forest_ key="forest" match={match} quiet={searching} />] : [],
    laptop: build('This laptop', [
      {
        key: 'Cards on the desktop',
        foot: t('They lie on the desktop behind your windows. Pull them where you want them; the other button of the mouse has the rest. The same is on the button in the taskbar: press it with the other button.'),
        rows: [
          { key: 'Cards on the desktop', words: ['Widgets', 'Start studying', 'Coffee', "Today's challenges"], el: <Row key="desk" title={t('Cards on the desktop')}><Toggle on={!!S.desk?.on} onFlip={v => { set('desk', { ...DESK, ...S.desk, on: v }); app.push(); }} label={t('Cards on the desktop')} id="set-desk" /></Row> },
          { key: 'Which cards', words: CARDS.map(x => x[2]), el: <DeskCards key="deskCards" app={app} /> },
          { key: 'How big the cards are', el: <Row key="deskSize" title={t('How big the cards are')}><Seg items={[[0.85, t('Small')], [1, t('Medium')], [1.2, t('Large')]]} value={S.desk?.size ?? 1} onPick={v => set('desk', { ...DESK, ...S.desk, size: v })} id="set-deskSize" /></Row> },
        ],
      },
      {
        key: 'In Windows',
        foot: t('Find it in the corner of the taskbar.'),
        rows: [
          { key: 'Stay beside the clock when the window is closed', words: ['Find it in the corner of the taskbar.'], el: <Row key="stay" title={t('Stay beside the clock when the window is closed')}>{tog('stay')}</Row> },
          { key: 'Open it with Windows', el: <Row key="login" title={t('Open it with Windows')}>{tog('login')}</Row> },
          { key: 'Messages on the desktop', el: <Row key="toasts" title={t('Messages on the desktop')}>{tog('toasts')}</Row> },
        ],
      },
      {
        key: 'Your data',
        foot: t('For Excel: a line for every session, the same as on the iPad.'),
        rows: [
          { key: 'The study log as a table', words: ['For Excel: a line for every session, the same as on the iPad.', 'Export study log (CSV)', 'CSV', 'Excel'], el: <Row key="saveLog" title={t('The study log as a table')}><Btn small id="saveLog" onClick={async () => { const to = await window.pc.saveFile('SlidePace-log.csv', new TextEncoder().encode('\uFEFF' + app.store.csv())); if (to) app.toast({ plain: true, icon: 'check', title: t('Saved'), text: to.split(/[\\/]/).pop() }); }}>{t('Save it')}</Btn></Row> },
          { key: 'A backup as a file', words: ['In the same form as on the iPad.', 'Save it', 'Bring one in', 'Backup file', 'JSON'], el: <Row key="backup" title={t('A backup as a file')}><div class="st-ctrl"><Btn small id="saveBackup" onClick={async () => { const to = await window.pc.saveFile('SlidePace-backup.json', new TextEncoder().encode(JSON.stringify(app.wholeFile()))); if (to) app.toast({ plain: true, icon: 'check', title: t('Saved'), text: to.split(/[\\/]/).pop() }); }}>{t('Save it')}</Btn><Btn small id="openBackup" onClick={async () => { const [p] = await window.pc.choose('backup'); if (!p) return; try { const b = JSON.parse(await window.pc.readJson(p)); if (b.app !== 'SlidePace') throw 0; const r = app.bringBack(b); app.toast({ plain: true, icon: 'check', title: t('Brought in'), text: f('%@ {session|sessions}', Fmt.num(r.sessions)) }); } catch { app.toast({ plain: true, icon: 'alert', title: t('This is not a Trace backup file.') }); } }}>{t('Bring one in')}</Btn></div></Row> },
        ],
      },
      away.length > 0 && {
        key: 'Archived subjects',
        rows: away.map(s => ({ key: s.name, words: ['Archived subjects', 'Bring it back'], el: <Row key={s.id} title={s.name} dir="auto"><div class="st-ctrl"><span class="st-val num">{f('%@ in total', Fmt.duration(app.store.seconds(null, s.id)))}</span><Btn small onClick={() => app.store.updateSubject(s.id, { archived: false })}>{t('Bring it back')}</Btn></div></Row> })),
      },
    ]),
  };

  const shown = searching ? SECTIONS.filter(([id]) => views[id].length > 0) : SECTIONS.filter(([id]) => id === sec);
  const pickSec = id => { setSec(id); if (q) setQ(''); document.getElementById('settings')?.scrollTo(0, 0); };
  const navKey = e => { const d = e.key === 'ArrowDown' ? 1 : e.key === 'ArrowUp' ? -1 : 0; if (!d) return; e.preventDefault(); const i = SECTIONS.findIndex(x => x[0] === sec), n = SECTIONS[Math.max(0, Math.min(SECTIONS.length - 1, i + d))]; pickSec(n[0]); document.getElementById('sec-' + n[0])?.focus(); };

  return <div class="page" id="settings"><div class="st-wrap"><Head title={t('Settings')} />
    <div class="st-pane">
      <aside class="st-side">
        <div class="st-search">
          <Icon n="search" s={14} />
          <input value={q} onInput={e => setQ(e.currentTarget.value)} onKeyDown={e => { if (e.key === 'Escape') { e.stopPropagation(); if (q) setQ(''); else e.currentTarget.blur(); } }} placeholder={t('Search')} aria-label={t('Search')} autocomplete="off" dir="auto" id="settingsSearch" />
          {q && <button type="button" class="st-clear" aria-label={t('Clear search')} onClick={() => setQ('')}><Icon n="x" s={13} /></button>}
        </div>
        <nav class="st-nav" aria-label={t('Settings')} onKeyDown={navKey}>
          {SECTIONS.map(([id, name, icon, gap]) => {
            const on = !searching && sec === id, dim = searching && !views[id].length;
            return <button type="button" key={id} id={'sec-' + id} class={`st-nav-btn ${on ? 'on ' : ''}${dim ? 'st-dim ' : ''}${gap ? 'st-gap' : ''}`.trim()} aria-current={on ? 'page' : undefined} onClick={() => pickSec(id)}><Icon n={icon} s={16} /><span>{t(name)}</span></button>;
          })}
        </nav>
        <div class="st-meta">
          <div class="num">Trace {window.version}</div>
          <div class="ter num">{f('%@ {session|sessions}, %@', Fmt.num(app.store.sittings.length), Fmt.duration(app.store.seconds()))}</div>
          <button type="button" class="st-link" onClick={() => app.open('credits')} id="credits">{t('Pictures and thanks')}</button>
        </div>
      </aside>
      <div class="st-main">
        {shown.length ? shown.map(([id, name]) => <section key={id} class="st-sec"><h2 class="st-title">{t(name)}</h2>{views[id]}</section>) : <div class="st-empty"><span>{t('No matching settings. Try another word.')}</span><Btn small onClick={() => setQ('')} id="clearSearch">{t('Clear search')}</Btn></div>}
      </div>
    </div>
  </div></div>;
}
/** Whose pictures, letters and tools these are. */
export function CreditsSheet() {
  const app = useApp(), row = ([title, by, terms]) => <div class="line"><div class="grow"><div style="font-weight:500">{line(title.split(' · ').map(x => t(x)))}</div><div class="s sec" dir="auto">{by}</div></div><span class="xs ter">{terms}</span></div>;
  return <Sheet title={t('Pictures and thanks')} onClose={() => app.close()} w={680} id="creditsSheet"><h3 class="h">{t('The worlds')}</h3>{credits.worlds.map(row)}<p class="s sec" style="margin:10px 0 22px">{t('Every picture was changed for Trace: cut, coloured, and set in motion. Pictures under CC BY-SA 4.0 stay under it in their new form.')}</p><h3 class="h">{t('Icons, lettering, sound')}</h3>{credits.rest.map(row)}{row([t('This laptop'), 'Electron, Chromium, Preact, Lucide, PDF.js, Tesseract, fflate, jsQR', 'MIT, BSD, ISC, Apache 2.0'])}</Sheet>;
}
/** His own background: its name, its colour, and how it lives. */
function OwnWorld({ app, w }) {
  const [ask, setAsk] = useState(false), [accents, setAccents] = useState([w.accent]), put = (k, v) => app.changeWorld(w.id, { [k]: v }), words = dark => { if (dark === w.dark) return; const i = new Image(); i.onload = () => { const c = colours(i, dark); app.changeWorld(w.id, { dark, background: c.background, card: c.card, accent: c.accents[0] }); }; i.src = cardOf(w.id); }, pick = (k, list, title) => <div class="own"><span class="xs sec">{title}</span><Menu cls="pick" style={{ minWidth: 150 }} id={'own-' + k} label={title} items={list.map(([v, n]) => ({ title: t(n), on: w[k] === v, act: () => put(k, v) }))}><span class="grow">{t(list.find(x => x[0] === w[k])?.[1] ?? '')}</span><Icon n="down" s={14} /></Menu></div>;
  useEffect(() => { setAsk(false); const i = new Image(); i.onload = () => { const l = colours(i, w.dark).accents; setAccents([...new Set([w.accent, ...l])].slice(0, 6)); }; i.src = cardOf(w.id); }, [w.id, w.dark]);
  return <div class="card" id="ownWorld" style="margin:0 0 6px"><div class="row" style="gap:16px;flex-wrap:wrap"><Field value={w.name} onChange={v => put('name', v.trim().slice(0, 40))} placeholder={t('Name')} style={{ width: 240 }} id="ownName" /><span class="grow" /><div class="row" style="gap:7px">{accents.map(c => <button type="button" aria-label={c} class="dotc" style={{ width: 26, height: 26, borderRadius: 13, background: c, boxShadow: w.accent === c ? '0 0 0 2px var(--card),0 0 0 4px var(--ink)' : 'none' }} onClick={() => put('accent', c)} />)}</div><div style="width:230px"><Seg items={[['l', t('Light words')], ['d', t('Dark words')]]} value={w.dark ? 'l' : 'd'} onPick={v => words(v === 'l')} id="ownDark" /></div></div>
    <div class="row" style="gap:18px;margin-top:14px;flex-wrap:wrap;align-items:flex-end">{!w.film && <>{pick('motion', MOTION, t('Movement'))}{pick('air', AIR, t('In the air'))}{pick('light', LIGHT, t('Light'))}<div class="own"><span class="xs sec">{t('Brightness')}</span><input type="range" min="0.35" max="1" step="0.01" value={w.brightness} onInput={e => put('brightness', +e.target.value)} style="width:150px;height:38px;accent-color:var(--accent)" id="ownBright" /></div></>}<span class="grow" />{ask ? <div class="row" style="gap:8px"><span class="s sec">{t('Only the copy inside Trace goes.')}</span><Btn small red onClick={() => app.dropWorld(w.id)} id="ownGone">{t('Delete')}</Btn><Btn small plain onClick={() => setAsk(false)}>{t('Cancel')}</Btn></div> : <Btn small plain icon="trash" onClick={() => setAsk(true)} id="ownDelete">{t('Delete')}</Btn>}</div></div>;
}
export function Worlds() {
  const app = useApp(), [busy, setBusy] = useState(false), have = new Set([...window.worldIDs, ...app.settings.myWorlds.map(w => w.id)]), l = app.themes.filter(x => x.id === 'system' || have.has(x.id)), own = app.settings.myWorlds.find(w => w.id === app.settings.theme), groups = [[t('Your pictures'), [...l.filter(x => x.own).reverse(), ...l.filter(x => x.group === 'mine' && !x.own)]], [t('Films and far places'), l.filter(x => x.group === 'cinema')], [t('Moods'), l.filter(x => x.group === 'mood')]];
  const add = async () => { const [p] = await window.pc.choose('world'); if (!p) return; setBusy(true); try { await app.addWorld(p); } catch (e) { app.toast({ plain: true, icon: 'alert', title: e.message }); } setBusy(false); };
  return <div class="page" id="worlds"><div class="wide" style="max-width:1240px"><Head title={t('Worlds')} sub={t('Every one of them moves.')} />{groups.map(([n, x], i) => <>{(x.length > 0 || !i) && <h2 class="h halo" style="margin:20px 0 13px">{n}</h2>}{!i && own && <OwnWorld app={app} w={own} key={own.id} />}<div class="worlds" style={!i && own ? 'margin-top:14px' : undefined}>{!i && <button type="button" class="addWorld" onClick={add} disabled={busy} id="addWorld"><Icon n={busy ? 'again' : 'image'} s={26} style={{ animation: busy ? 'turn 1s linear infinite' : undefined }} /><span>{busy ? t('One moment') : t('A picture or a film of yours')}</span></button>}{x.map(w => <button type="button" id={'world-' + w.id} class={app.settings.theme === w.id ? 'on' : ''} style={{ backgroundImage: w.id === 'system' ? 'linear-gradient(100deg,transparent 50%,#0008 50%),url(worlds/light.card.jpg)' : `url(${cardOf(w.id)})` }} onClick={() => app.set('theme', w.id)}><b>{isArabic() && w.name_ar ? w.name_ar : w.own ? w.name : t(w.name)}</b></button>)}</div></>)}</div></div>;
}
export { Art };
