// Prova nel browser: TV (Godot web) + telefoni veri collegati con la rete "locale" (BroadcastChannel) + ospiti di prova.
// node tests/web.mjs [telefoni] [bot]
import { createRequire } from 'module';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PW || '/opt/npm-tools/node_modules/playwright');
import http from 'http';
import fs from 'fs';
import path from 'path';
const dir = path.resolve('build/web');
const out = '/tmp/web';
fs.mkdirSync(out, { recursive: true });
const NT = Number(process.argv[2] || 3), NB = Number(process.argv[3] || 5);
const MODO = process.env.MODO || 'sa';
const tipi = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.css': 'text/css', '.ttf': 'font/ttf', '.png': 'image/png' };
http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]); if (p.endsWith('/')) p += 'index.html';
  const f = path.join(dir, p); if (!fs.existsSync(f)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': tipi[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(res);
}).listen(8765);
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows'] });
const ctx = await browser.newContext();
const errori = [];
const tv = await ctx.newPage();
await tv.setViewportSize({ width: Number(process.env.LARG || 1280), height: Number(process.env.ALT || 720) });
tv.on('console', (m) => { if (m.type() === 'error') errori.push('TV: ' + m.text()); });
tv.on('pageerror', (e) => errori.push('TV: ' + e.message));
await tv.goto(`http://localhost:8765/index.html?rete=locale&auto=1&noschermo&veloce&azioni=2&modo=${MODO}&prova=${NB}&parti_con=${NT + NB}`);
let codice = '';
for (let i = 0; i < 200 && !codice; i++) { await tv.waitForTimeout(1000); codice = await tv.evaluate(() => window.FR?.codice?.() || ''); }
console.log('codice', codice);
const tel = [];
async function clic(p, sel, n = -1) {
  for (let t = 0; t < 6; t++) {
    try { if (n >= 0) await p.locator(sel).nth(n).click({ timeout: 3000 }); else await p.click(sel, { timeout: 3000 }); return true; } catch (e) { await p.waitForTimeout(250); }
  }
  return false;
}
for (let k = 0; k < NT; k++) {
  const p = await ctx.newPage();
  await p.setViewportSize({ width: 390, height: 844 });
  p.on('pageerror', (e) => errori.push('TEL' + k + ': ' + e.message));
  p.on('console', (m) => { if (m.type() === 'error') errori.push('TEL' + k + ': ' + m.text()); });
  await p.goto(`http://localhost:8765/telefono.html?s=${codice}&rete=locale`);
  await p.waitForSelector('#nome', { timeout: 20000 });
  if (k === 0) await p.screenshot({ path: `${out}/t_nome.png` });
  await p.fill('#nome', ['Stefano', 'Laura', 'Marco', 'Giulia'][k]);
  await p.click('#entra');
  await p.waitForTimeout(800);
  tel.push(p);
}
await tv.waitForTimeout(6000);
await tv.screenshot({ path: `${out}/tv_storia.png` });
for (let k = 0; k < NT; k++) {
  await tel[k].waitForSelector('.schede', { timeout: 30000 });
  await tel[k].screenshot({ path: `${out}/t${k}_storia.png`, fullPage: false });
}
await tel[0].click('[data-tab=ore]'); await tel[0].waitForTimeout(300); await tel[0].screenshot({ path: `${out}/t0_ore.png` });
for (let k = 0; k < NT; k++) { await tel[k].click('[data-tab=storia]'); await tel[k].waitForTimeout(200); await tel[k].evaluate(() => document.querySelector('.corpo').scrollTo(0, 99999)); await tel[k].click('[data-k=letto]'); }
await tv.waitForTimeout(5000);
// indagine: ogni telefono perquisisce e interroga
async function giro(round) {
  for (let k = 0; k < NT; k++) {
    const p = tel[k];
    // risponde alle domande in arrivo
    for (let r = 0; r < 4; r++) {
      if (await p.$('[data-r]')) { if (k === 0 && round === 1) await p.screenshot({ path: `${out}/t0_domanda.png` }); await clic(p, '[data-r]'); await p.waitForTimeout(400); }
    }
    await clic(p, '[data-tab=indaga]');
    await p.waitForTimeout(300);
    for (let a = 0; a < 3; a++) {
      while (await p.$('[data-k=visto]')) { await clic(p, '[data-k=visto]'); await p.waitForTimeout(150); }
      if (await p.$('[data-r]')) { await clic(p, '[data-r]'); await p.waitForTimeout(400); }
      const s = await p.$('[data-sub=cerca]');
      if (!s) break;
      if (await p.$('[data-sub=""]')) { await clic(p, '[data-sub=""]'); await p.waitForTimeout(150); }
      if ((a + k) % 2 === 0) {
        await clic(p, '[data-sub=cerca]'); await p.waitForTimeout(200);
        if (k === 0 && round === 1 && a === 0) await p.screenshot({ path: `${out}/t0_mappa.png` });
        const st = ['biblioteca', 'studio', 'serra', 'cucina', 'salone', 'camera'][(a + k + round) % 6];
        await clic(p, `[data-st=${st}]`);
      } else {
        await clic(p, '[data-sub=chiedi]'); await p.waitForTimeout(200);
        const na = await p.locator('[data-a]').count(); await clic(p, '[data-a]', (k + round) % Math.max(na, 1)); await p.waitForTimeout(150);
        await clic(p, '[data-q=dove]'); await p.waitForTimeout(150); await clic(p, '[data-h="16"]'); await p.waitForTimeout(150);
        if (k === 0 && round === 1) await p.screenshot({ path: `${out}/t0_chiedi.png` });
        await clic(p, '[data-k=chiedi]');
      }
      await p.waitForTimeout(1500);
      if (k === 0 && round === 1 && a === 0) await p.screenshot({ path: `${out}/t0_trovato.png` });
    }
  }
}
let foto = false;
for (let it = 0; it < 80; it++) {
  if (await tel[0].$('[data-tab=accusa]')) break;
  await giro(it === 0 ? 1 : 2);
  if (!foto) { await tv.screenshot({ path: `${out}/tv_indagine.png` }); foto = true; }
  if (process.env.CORTO) {
    await tel[0].waitForTimeout(3000);
    await clic(tel[0], '[data-tab=taccuino]'); await tel[0].waitForTimeout(500); await tel[0].screenshot({ path: `${out}/t0_taccuino.png` });
    await clic(tel[0], '[data-tab=villa]'); await tel[0].waitForTimeout(500);
    for (const o of [14, 16]) { await clic(tel[0], `[data-ov="${o}"]`); await tel[0].waitForTimeout(400); await tel[0].screenshot({ path: `${out}/t0_villa_${o}.png` }); }
    await clic(tel[0], '[data-vs=biblioteca]'); await tel[0].waitForTimeout(300); await clic(tel[0], '[data-nv]', 1); await tel[0].waitForTimeout(300);
    await tel[0].screenshot({ path: `${out}/t0_villa_nota.png` });
    await clic(tel[0], '[data-k=chiudivilla]'); await tel[0].waitForTimeout(300); await tel[0].screenshot({ path: `${out}/t0_villa_dopo.png` });
    console.log('errori:', errori.length ? errori.slice(0, 20).join('\n') : 'nessuno');
    await browser.close(); process.exit(0);
  }
  await tv.bringToFront();
  await tv.waitForTimeout(2500);
}
await tv.screenshot({ path: `${out}/tv_dopo.png` });
for (let k = 0; k < NT; k++) { await tel[k].click('[data-tab=indaga]').catch(() => {}); await tel[k].waitForTimeout(300); await tel[k].screenshot({ path: `${out}/t${k}_dopo.png` }); }
await tel[0].click('[data-tab=taccuino]').catch(() => {}); await tel[0].waitForTimeout(300); await tel[0].screenshot({ path: `${out}/t0_taccuino.png` });
// accusa
for (let k = 0; k < NT; k++) {
  const p = tel[k];
  await p.waitForSelector('[data-tab=accusa]', { timeout: 120000 });
  await clic(p, '[data-tab=accusa]'); await p.waitForTimeout(300);
  for (const x of ['c', 'a', 's', 'o']) await clic(p, `[data-ac=${x}]`, 0);
  if (k === 0) await p.screenshot({ path: `${out}/t0_accusa.png` });
  await clic(p, '[data-k=accusa]'); await p.waitForTimeout(500);
}
await tv.bringToFront();
await tv.waitForTimeout(12000);
await tv.screenshot({ path: `${out}/tv_racconto.png` });
await tv.waitForTimeout(16000);
await tv.screenshot({ path: `${out}/tv_fine.png` });
await tel[0].waitForTimeout(1000);
await tel[0].screenshot({ path: `${out}/t0_fine.png` });
console.log('errori:', errori.length ? errori.slice(0, 20).join('\n') : 'nessuno');
await browser.close();
process.exit(0);
