// Writes the made-up kingdom for the iPad's tests by finger: every deed with its milliseconds after the founding. node uitown.mjs FILE
import { events } from './town.mjs'; import fs from 'fs';
const l = events({ days: 0, now: 36e5 }).map(({ at, tz, ...e }) => [at, e]); for (const [, e] of l) if (e.c) e.c = Math.round(e.c / 10); l.push([3e6, { k: 'mark', id: 'gift', key: 'gift', c: 900, g: { grain: 200, bread: 90, fish: 40, milk: 60, eggs: 80, wood: 260, stone: 180, iron: 60, planks: 40, tools: 20, leather: 20, cloth: 20, pottery: 20, oil: 20 } }]);
fs.writeFileSync(process.argv[2], JSON.stringify(l) + '\n'); console.log(l.length, 'deeds,', fs.statSync(process.argv[2]).size, 'bytes');
