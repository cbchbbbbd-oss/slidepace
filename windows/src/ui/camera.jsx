// Linking with the iPad without typing: the iPad shows a square (after Face ID), and the camera of the laptop reads the link and the token from it.
import jsQR from 'jsqr'; import { useApp, Icon, Art, Btn, Sheet, Field, useState, useEffect, useRef } from './kit.jsx'; import { t, f, Fmt } from './core.js'; import { sound } from './sound.js';

/** "SP1|deployment|token", as the iPad writes it. */
export function readSquare(text) { const p = String(text).split('|'); if (p.length !== 3 || p[0] !== 'SP1' || !p[1] || !p[2]) return null; return { url: /^https?:/.test(p[1]) ? p[1] : `https://script.google.com/macros/s/${p[1]}/exec`, token: p[2] }; }
const TROUBLE = { NotAllowedError: () => t('Windows does not let apps use the camera. Allow it under Settings, Privacy and security, Camera.'), NotFoundError: () => t('No camera was found on this laptop.'), NotReadableError: () => t('Another program is using the camera. Close it and try again.') };

function Eye({ onFound, onTrouble }) {
  const video = useRef(null), [live, setLive] = useState(false);
  useEffect(() => {
    let stream = null, on = true, timer = 0; const c = document.createElement('canvas'), g = c.getContext('2d', { willReadFrequently: true });
    const look = () => { if (!on) return; const v = video.current; if (v?.videoWidth) { const k = Math.min(1, 960 / v.videoWidth); c.width = Math.round(v.videoWidth * k); c.height = Math.round(v.videoHeight * k); g.drawImage(v, 0, 0, c.width, c.height); const q = jsQR(g.getImageData(0, 0, c.width, c.height).data, c.width, c.height, { inversionAttempts: 'dontInvert' }), r = q && readSquare(q.data); if (r) { on = false; c.width = 0; onFound(r); return; } } timer = setTimeout(look, 130); };
    (async () => { try { stream = await navigator.mediaDevices.getUserMedia({ audio: false, video: { width: { ideal: 1280 }, height: { ideal: 720 } } }); if (!on) return stream.getTracks().forEach(x => x.stop()); video.current.srcObject = stream; await video.current.play(); setLive(true); look(); } catch (e) { if (on) onTrouble((TROUBLE[e.name] ?? (() => t('The camera could not be started.')))()); } })();
    return () => { on = false; clearTimeout(timer); stream?.getTracks().forEach(x => x.stop()); };
  }, []);
  return <div class="eye"><video ref={video} muted playsinline style={{ opacity: live ? 1 : 0 }} /><i /><i /><i /><i />{!live && <span class="s">{t('The camera is waking up')}</span>}</div>;
}

export function PairSheet() {
  const app = useApp(), [way, setWay] = useState('eye'), [trouble, setTrouble] = useState(null), [busy, setBusy] = useState(false), [got, setGot] = useState(null), [url, setUrl] = useState(app.sync.url), [token, setToken] = useState('');
  const go = async (u, k) => { setBusy(true); setTrouble(null); const r = await app.connect(u, k); setToken(''); setBusy(false); if (r.ok) { sound.play('chime', 0.6); setGot(r); } else { setTrouble(r.text); setWay('type'); setUrl(u); } }, close = () => app.close();
  if (got) return <Sheet title={t('Your iPad')} onClose={close} id="pairSheet" foot={<Btn main big cls="grow" onClick={() => { close(); app.go('home'); }} id="pairDone">{t('Show me')}</Btn>}><div class="mid" style="padding:18px 0 8px"><Art name="trophy" s={96} style={{ margin: '0 auto 14px' }} /><div class="t" style="font-size:27px" id="pairSays">{got.hours ? f('%@ came over from your iPad', Fmt.duration(got.hours)) : t('Connected')}</div><p class="sec" style="margin:8px auto 0;max-width:44ch">{got.hours ? f('%@ {session|sessions}, your lectures, your books and your achievements. From now on both devices tell each other what is new.', Fmt.num(got.sessions)) : t('As soon as the iPad saves its next backup, everything you studied is here too.')}</p></div></Sheet>;
  return <Sheet title={t('Connect your iPad')} onClose={close} w={640} id="pairSheet">
    {busy ? <div class="mid" style="padding:70px 0"><Icon n="cloud" s={54} style={{ color: 'var(--accent)', margin: '0 auto 12px', display: 'block' }} /><div class="t" style="font-size:21px">{t('Everything you studied is coming over')}</div><div class="s sec" style="margin-top:6px">{t('The first time takes a moment.')}</div></div> : way === 'eye' ? <>
      <Eye key={trouble ?? ''} onFound={r => go(r.url, r.token)} onTrouble={x => { setTrouble(x); setWay('type'); }} />
      <ol class="steps"><li>{t('On the iPad open Settings, and there “Backup to Google Drive”.')}</li><li>{t('Press “Connect a laptop”. A square appears.')}</li><li>{t('Hold the iPad in front of this camera until it chimes.')}</li></ol>
      <Btn plain small onClick={() => { setTrouble(null); setWay('type'); }} id="pairType">{t('Type the link and the token instead')}</Btn></> : <div class="col" style="gap:12px">
      {trouble && <div class="bad s" id="pairTrouble">{trouble}</div>}<p class="sec s">{t('The same link and token as on the iPad.')}</p><Field live value={url} onChange={setUrl} placeholder="https://script.google.com/macros/s/…/exec" dir="ltr" id="relayUrl" /><Field live value={token} onChange={setToken} type="password" placeholder={t('Token')} dir="ltr" id="relayToken" onEnter={() => go(url, token)} />
      <div class="row" style="gap:10px"><Btn main disabled={!url.trim() || !token.trim()} onClick={() => go(url, token)} id="relaySave">{t('Connect')}</Btn><Btn plain icon="video" onClick={() => { setTrouble(null); setWay('eye'); }} id="pairEye">{t('Show it to the camera')}</Btn></div></div>}
    <div class="xs ter row" style="gap:7px;margin-top:14px"><Icon n="lock" s={13} />{t('Windows locks the token to your account on this laptop. It is never shown again and never sent anywhere but to your own link.')}</div></Sheet>;
}
