// The pages of the kingdom are one object made of many files: no two files may give a page the same name, or one silently takes the place of the other.
import assert from 'assert/strict'; import fs from 'fs';
const dir = new URL('../src/', import.meta.url), ui = fs.readFileSync(new URL('ui.js', dir), 'utf8').replaceAll('\r', ''), at = new Map(), twice = [];
const files = fs.readdirSync(dir).filter(f => /Pages\b/.test(ui) && /^(ui|learn|lands|.*pages)\.js$/.test(f));
for (const f of files) for (const m of fs.readFileSync(new URL(f, dir), 'utf8').replaceAll('\r', '').matchAll(/^  (?:async )?([a-zA-Z_]\w*)\(.*\) \{/gm)) { const n = m[1]; if (['constructor', 'if', 'for', 'while', 'switch', 'return'].includes(n)) continue; if (at.has(n)) twice.push(`${n}: ${at.get(n)} and ${f}`); else at.set(n, f); }
assert.ok(files.length > 6 && at.size > 150, files.length + ' ' + at.size); assert.deepEqual(twice, []);
console.log(`ok   ${at.size} pages and parts in ${files.length} files, each with a name of its own`);
