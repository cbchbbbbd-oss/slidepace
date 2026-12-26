// How many slides a PDF or a PowerPoint has. It is read here on the laptop and goes nowhere.
import { unzipSync, strFromU8 } from 'fflate';
let pdf = null;
export async function pdfjs() { if (!pdf) { pdf = await import(/* webpackIgnore: true */ './pdf.mjs'); pdf.GlobalWorkerOptions.workerSrc = 'pdf.worker.mjs'; } return pdf; }
export async function readFile(path) {
  const name = path.split(/[\\/]/).pop().replace(/\.(pdf|pptx)$/i, '').trim(), b = await window.pc.bytes(path); if (!b) return name && /\.(pdf|pptx)$/i.test(path) ? { name, pages: null } : null;
  try { return { name, pages: /\.pptx$/i.test(path) ? slides(new Uint8Array(b)) : await pages(new Uint8Array(b)) }; } catch { return { name, pages: null }; }
}
function slides(b) { const list = Object.keys(unzipSync(b, { filter: f => /^ppt\/slides\/slide\d+\.xml$/.test(f.name) || f.name === 'ppt/presentation.xml' })), z = unzipSync(b, { filter: f => f.name === 'ppt/presentation.xml' })['ppt/presentation.xml'], ids = z ? (strFromU8(z).match(/<p:sldId\s/g) ?? []).length : 0; return ids || list.filter(n => n.includes('/slides/')).length || null; }
async function pages(b) { const lib = await pdfjs(), d = await lib.getDocument({ data: b, isEvalSupported: false, disableFontFace: true, useSystemFonts: false, stopAtErrors: false }).promise, n = d.numPages; await d.destroy(); return n || null; }
