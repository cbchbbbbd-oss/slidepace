// The only door between the pages and the laptop. Pages never see the token, the disk or any other program.
import { contextBridge, ipcRenderer as ipc, webUtils } from 'electron';
const on = name => f => { const g = (_, ...a) => f(...a); ipc.on(name, g); return () => ipc.removeListener(name, g); };
contextBridge.exposeInMainWorld('pc', {
  load: () => ipc.invoke('disk:load'), append: t => ipc.sendSync('disk:append', t), save: t => ipc.sendSync('disk:save', t), live: t => ipc.sendSync('disk:live', t), settings: t => ipc.send('disk:settings', t), places: t => ipc.send('disk:places', t), twin: t => ipc.send('disk:twin', t), film: n => ipc.invoke('film:read', n),
  keepPicture: (folder, name, bytes) => ipc.invoke('picture:keep', folder, name, bytes), picture: (folder, name) => ipc.invoke('picture:read', folder, name), dropPicture: (folder, name) => ipc.invoke('picture:drop', folder, name), pictures: folder => ipc.invoke('picture:list', folder), keepFilm: (from, id) => ipc.invoke('film:keep', from, id), dropWorld: id => ipc.invoke('world:drop', id),
  relay: { has: () => ipc.invoke('relay:has'), set: (u, t) => ipc.invoke('relay:set', u, t), forget: () => ipc.invoke('relay:forget'), call: (a, n, c) => ipc.invoke('relay:call', a, n, c) },
  prayers: () => ipc.invoke('prayers:page'),
  ready: () => ipc.send('page:ready'), window: w => ipc.send('window:do', w), onWindow: on('window'), mini: v => ipc.send('mini:show', v), miniState: s => ipc.send('mini:state', s), miniReady: () => ipc.send('mini:ready'), miniDo: w => ipc.send('mini:do', w), miniMove: w => ipc.send('mini:move', w), miniShape: s => ipc.send('mini:shape', s), onMini: on('mini'), onMiniScale: on('mini:scale'), onState: on('state'),
  state: s => ipc.send('state', s), onDo: on('do'), onGo: on('go'), onPower: on('power'), onFiles: on('files'), firstFiles: () => ipc.invoke('files:first'), keys: m => ipc.invoke('keys', m), tell: m => ipc.send('tell', m), flash: () => ipc.send('flash'), login: v => ipc.send('login', v),
  pathOf: f => webUtils.getPathForFile(f), openFile: f => ipc.invoke('file:open', f), bytes: f => ipc.invoke('file:bytes', f), timetable: f => ipc.invoke('file:timetable', f), choose: k => ipc.invoke('file:choose', k), readPicture: f => ipc.invoke('file:picture', f), readJson: f => ipc.invoke('file:json', f), saveFile: (n, b) => ipc.invoke('file:save', n, b), library: t => ipc.invoke('library:data', t),
  testing: process.argv.includes('--sp-test'), dir: process.argv.find(a => a.startsWith('--sp-dir='))?.slice(9), told: x => ipc.invoke('told', x), platform: process.platform,
});
