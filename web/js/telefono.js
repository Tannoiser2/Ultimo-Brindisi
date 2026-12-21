// Il taccuino del commensale: si entra col QR, si legge la propria storia, si indaga (perquisire le stanze,
// interrogare gli altri), si risponde alle domande e a mezzanotte si accusa.
// Le regole girano sulla TV: qui arrivano lo stato pubblico e, velati e compressi, i segreti di questo giocatore.
import { creaRete, RADICE, vela } from './rete.js';
import { sbloccaAudio, suona } from './suoni.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const SUFF = q.get('rete') ? '&rete=' + q.get('rete') : '';
let rete = null;
let codice = (q.get('s') || '').toUpperCase().replace(/[^A-Z]/g, '');
let uid = '';
let nome = localStorage.getItem('ub_nome') || '';
let seat = -1;
let posti = {};
let S = null;          // stato mandato dalla TV
let mio = null;        // i miei segreti (scheda, registro, domande)
let io = -1;           // il mio indice nella partita
let scheda = 'storia';
let sub = '';          // '', 'cerca', 'chiedi'
let sel = { a: -1, q: '', h: 0 };
let acc = null;
let risposte = {};     // id domanda -> true (già risposta da qui)
let inviando = false;
let versioneVista = -1;
let visti = -1;
let novita = [];
let ultimoHtml = '';
let toccatoAlle = 0;   // mentre il dito è sullo schermo non si ridisegna (il tocco non va perso)
let ridisegnoInAttesa = null;

// ------------------------------------------------------------------ dati fissi (gli stessi di scripts/dati.gd)
const STANZE = {
  salone: { n: 'Salone', p: 0, c: true, l: true }, pranzo: { n: 'Sala da pranzo', p: 0, c: false, l: true },
  biblioteca: { n: 'Biblioteca', p: 0, c: true, l: false }, cucina: { n: 'Cucina', p: 0, c: false, l: false },
  serra: { n: 'Serra', p: 0, c: false, l: true }, biliardo: { n: 'Sala del biliardo', p: 0, c: true, l: false },
  studio: { n: 'Studio del Conte', p: 1, c: true, l: true }, camera: { n: 'Camera padronale', p: 1, c: true, l: false },
  galleria: { n: 'Galleria dei ritratti', p: 1, c: false, l: true }, musica: { n: 'Sala della musica', p: 1, c: false, l: false },
};
const ARMI = {
  tagliacarte: 'Tagliacarte d\'argento', pugnale: 'Pugnale ornamentale', forbici: 'Forbici da potatura', attizzatoio: 'Attizzatoio',
  candelabro: 'Candelabro d\'argento', statuetta: 'Statuetta di bronzo', stecca: 'Stecca da biliardo', arsenico: 'Arsenico per i topi',
  laudano: 'Boccetta di laudano', rivoltella: 'Rivoltella del Conte', cordone: 'Cordone delle tende',
};
const ORE_DELITTO = [15, 16, 17, 18];
const ORE = [14, 15, 16, 17, 18];
const COLORI = ['#c72626', '#2961c7', '#269447', '#d9a81f', '#85389e', '#e6731a', '#1a999e', '#d96699', '#734d2e', '#8c9e26', '#ebebe0', '#404047'];
const DOMANDE = [
  { k: 'dove', t: 'Dove eri alle...?', ora: true },
  { k: 'chi', t: 'Chi c\'era con te alle...?', ora: true },
  { k: 'vittima', t: 'Quando hai visto il Conte per l\'ultima volta?' },
  { k: 'arma', t: 'Quale arma potevi procurarti?' },
  { k: 'indizio', t: 'Dimmi qualcosa che sai sul delitto.' },
  { k: 'voce', t: 'Chi altro aveva un motivo per uccidere il Conte?' },
];

function esc(s) { return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])); }
function chiave() { return uid + ':' + codice; }
function chiaveLoc(k) { return 'ub_' + k + '_' + codice + '_' + seat; }
function giocatori() { return S?.pub?.giocatori || []; }
function nomeG(i) { const g = giocatori()[i]; return g ? g.nome : '?'; }
function pgG(i) { const g = giocatori()[i]; return g ? g.pg : '?'; }
function pallino(i) { return `<span class="pallino" style="background:${COLORI[i % 12]}"></span>`; }

async function svelaGz(velato, k) {
  const s = atob(velato);
  const kb = new TextEncoder().encode(k || 'x');
  const b = new Uint8Array(s.length);
  for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i) ^ kb[i % kb.length] ^ ((i * 7 + 13) & 255);
  const flusso = new Blob([b]).stream().pipeThrough(new DecompressionStream('gzip'));
  return await new Response(flusso).text();
}

function atto(k, v) {
  if (seat < 0) return Promise.resolve();
  return rete.push(`${RADICE}/${codice}/acts`, { s: seat, k, v: vela(String(v ?? ''), chiave()) });
}

function testata() {
  const g = io >= 0 ? giocatori()[io] : null;
  return `<div class="testata"><h1>L'Ultimo Brindisi</h1><div class="chi">${g ? `<b>${pallino(io)}${esc(g.nome)}</b>${esc(g.pg)}` : (nome ? `<b>${esc(nome)}</b>` : '')}${codice ? ` <span class="tenue">${esc(codice)}</span>` : ''}</div></div>`;
}

// ------------------------------------------------------------------ ingresso
function schermataCodice(msg = '') {
  app.innerHTML = `${testata()}<div class="corpo ingresso">
    <div class="titolo">L'Ultimo Brindisi</div><div class="sotto">Delitto a Villa Ombrosa, 31 dicembre 1929</div>
    <div class="box oro"><h2>Siediti a tavola</h2><p>Scrivi il codice di 4 lettere che vedi sulla TV.</p>
    <input id="cod" maxlength="4" placeholder="CODICE" autocapitalize="characters" autocomplete="off">
    <button class="grande" id="vai">Entra</button>${msg ? `<p class="male">${esc(msg)}</p>` : ''}</div>
    <div class="box"><h3>Sei la TV?</h3><p>Apri il gioco sul televisore o sull'iPad che tutti vedono.</p>
    <a class="bottone" href="./${q.get('rete') ? '?rete=' + esc(q.get('rete')) : ''}">Apri la villa</a></div></div>`;
  const i = app.querySelector('#cod');
  const vai = () => { const c = i.value.toUpperCase().replace(/[^A-Z]/g, ''); if (c.length === 4) location.search = '?s=' + c + SUFF; };
  app.querySelector('#vai').onclick = vai;
  i.onkeydown = (e) => { if (e.key === 'Enter') vai(); };
}

function schermataNome(msg = '') {
  app.innerHTML = `${testata()}<div class="corpo ingresso">
    <div class="titolo">L'Ultimo Brindisi</div><div class="sotto">Delitto a Villa Ombrosa, 31 dicembre 1929</div>
    <div class="box oro"><h2>Come ti chiami?</h2><p class="tenue">Il tuo nome comparirà sulla TV accanto al tuo personaggio.</p>
    <input id="nome" maxlength="12" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">
    <button class="grande" id="entra">Siediti a tavola</button>${msg ? `<p class="male">${esc(msg)}</p>` : ''}</div></div>`;
  const i = app.querySelector('#nome');
  const entra = async () => {
    const n = i.value.trim().slice(0, 12);
    if (!n) return;
    nome = n;
    localStorage.setItem('ub_nome', nome);
    sbloccaAudio();
    await siediti();
  };
  app.querySelector('#entra').onclick = entra;
  i.onkeydown = (e) => { if (e.key === 'Enter') entra(); };
}

async function siediti() {
  const attuali = (await rete.get(`${RADICE}/${codice}/seats`)) || {};
  for (let i = 0; i < 12; i++) {
    if (attuali[i]?.uid === uid) { seat = i; ascoltaSegreto(); await rete.set(`${RADICE}/${codice}/seats/${i}`, { uid, name: nome }); disegna(); return; }
  }
  if (S && S.fase !== 'sala') { schermataNome('La cena è già cominciata: chiedi al padrone di casa di aspettarti alla prossima.'); return; }
  for (let i = 0; i < 12; i++) {
    if (attuali[i]) continue;
    try {
      await rete.set(`${RADICE}/${codice}/seats/${i}`, { uid, name: nome });
      seat = i;
      ascoltaSegreto();
      rete.set(`${RADICE}/${codice}/members/${uid}`, true).catch(() => {});
      disegna();
      return;
    } catch (e) { /* posto appena preso da un altro */ }
  }
  schermataNome('La tavola è al completo (12 commensali).');
}

function sala() {
  const l = S.g || [];
  app.innerHTML = `${testata()}<div class="corpo">
    <div class="box oro centro"><h2>Sei a tavola</h2><p class="racconto">Benvenuto a Villa Ombrosa. Quando tutti gli invitati sono arrivati, il padrone di casa avvia la cena dalla TV e qui comparirà la tua storia.</p></div>
    <div class="box"><h3>Gli invitati (${l.length})</h3>${l.map((n, i) => `<div>${pallino(i)}${esc(n)}</div>`).join('')}
    ${l.length < 4 ? '<p class="tenue piccolo">Servono almeno 4 commensali.</p>' : ''}</div>
    <div class="box"><h3>Come si gioca</h3><p class="piccolo">Riceverai un personaggio con un movente, un'arma a portata di mano e un'ora senza alibi, più il racconto del tuo pomeriggio ora per ora.
    A ogni portata hai alcune azioni: perquisire una stanza della villa o interrogare un altro commensale. Gli innocenti dicono sempre la verità. A mezzanotte si accusa: colpevole, arma, stanza e ora.</p></div></div>`;
}

// ------------------------------------------------------------------ partita
function corpoPartita() {
  const f = S.fase;
  const tabs = [['storia', 'Storia'], ['ore', 'Pomeriggio'], ['villa', 'Villa'], [f === 'accusa' ? 'accusa' : (f === 'fine' ? 'fine' : 'indaga'), f === 'accusa' ? 'Accusa' : (f === 'fine' ? 'Verità' : 'Indaga')], ['taccuino', 'Taccuino']];
  if (!tabs.some((t) => t[0] === scheda)) scheda = tabs[3][0];
  let h = '';
  if (scheda === 'storia') h = vistaStoria();
  else if (scheda === 'ore') h = vistaOre();
  else if (scheda === 'villa') h = vistaVilla();
  else if (scheda === 'indaga') h = vistaIndaga();
  else if (scheda === 'taccuino') h = vistaTaccuino();
  else if (scheda === 'accusa') h = vistaAccusa();
  else if (scheda === 'fine') h = vistaFine();
  const nuove = novita.length;
  const html = `${testata()}<div class="corpo">${h}</div>
    <div class="schede">${tabs.map((t) => `<button data-tab="${t[0]}" class="${t[0] === scheda ? 'si' : ''}">${t[1]}${t[0] === 'indaga' && nuove ? `<span class="badge">${nuove}</span>` : ''}</button>`).join('')}</div>
    ${foglioDomanda() || foglioVilla()}`;
  if (html === ultimoHtml) return;
  ultimoHtml = html;
  app.innerHTML = html;
  app.querySelectorAll('[data-tab]').forEach((b) => b.onclick = () => { scheda = b.dataset.tab; sub = ''; disegna(); app.querySelector('.corpo')?.scrollTo(0, 0); });
  collega();
}

function barraPortata() {
  const az = mio?.az ?? 0;
  const tot = S.pub?.azioni ?? 3;
  let pal = '';
  if (S.fase === 'indagine') for (let i = 0; i < tot; i++) pal += `<i class="${i < az ? '' : 'usata'}"></i>`;
  return `<div class="portata"><div><div class="nome">${esc(S.pub?.nome_portata || '')}</div><div class="ora">Villa Ombrosa, ore ${esc(S.orario || '')}</div></div>
    <div class="azioni">${S.fase === 'indagine' ? `<span class="tenue piccolo">azioni</span>${pal}` : ''}</div></div>`;
}

function vistaStoria() {
  const s = mio?.sch;
  if (!s) return '<div class="box">Sto aprendo la tua busta...</div>';
  let h = barraPortata();
  h += `<div class="box oro"><span class="etichetta">Il tuo personaggio</span><h2>${esc(s.pg)}</h2><p class="racconto">${esc(s.chi)}</p>
    <p class="piccolo tenue">${esc(s.tratti)}</p></div>`;
  if (s.segreto) h += `<div class="box rosso"><h2 class="male">Sei l'assassino</h2><p class="racconto">${esc(s.segreto.replace(/^SEI TU L'ASSASSINO\. /, ''))}</p></div>`;
  h += `<div class="box"><span class="etichetta">Movente</span><h3>${esc(s.movente_t)}</h3><p class="racconto">${esc(s.movente)}</p></div>`;
  h += `<div class="box"><span class="etichetta">Arma a portata di mano</span><h3>${esc(s.arma_t)}</h3><p class="racconto">${esc(s.arma)}</p></div>`;
  h += `<div class="box"><span class="etichetta">Occasione</span><p class="racconto">${esc(s.occasione)}</p></div>`;
  h += `<div class="box"><span class="etichetta">Cosa sai</span>${(s.sai || []).map((t) => `<p class="racconto">${esc(t)}</p>`).join('')}</div>`;
  h += `<details class="box"><summary>Il delitto (da leggere a voce alta)</summary><p class="racconto">${esc(S.pub?.intro || '')}</p></details>`;
  if (S.fase === 'storia') {
    const letto = localStorage.getItem(chiaveLoc('letto')) === '1';
    h += letto ? '<div class="box centro ok">Hai letto la tua storia. Aspetta l\'antipasto.</div>' : '<button class="grande" data-k="letto">Ho letto la mia storia</button>';
  }
  return h;
}

function vistaOre() {
  const s = mio?.sch;
  if (!s) return '';
  let h = '<div class="box oro"><h2>Il tuo pomeriggio</h2><p class="piccolo tenue">Dove eri, con chi e cosa hai visto, ora per ora. Gli innocenti devono rispondere sempre la verità.</p>';
  for (const r of s.ore) {
    h += `<div class="ora-riga ${r.st === '' || /^Da (solo|sola)/.test(r.testo) ? 'sola' : ''}"><div class="h">${r.h}:00</div><div><div class="st">${esc(r.nome)}</div><div class="tx">${esc(r.testo)}</div></div></div>`;
  }
  return h + '</div>';
}

function mappa(sceltaCb) {
  const qui = mio?.st;
  const gente = {};
  giocatori().forEach((g, i) => { (gente[g.st] = gente[g.st] || []).push(i); });
  const tr = mio?.trovati || {};
  const b = (k) => {
    const s = STANZE[k];
    const pall = (gente[k] || []).map((i) => `<span class="pallino" style="background:${COLORI[i % 12]};width:9px;height:9px;margin:0 1px"></span>`).join('');
    const seg = `${s.c ? 'camino · ' : ''}<span class="tenda" style="background:${s.l ? '#4d7acc' : '#b32424'}"></span>${tr[k] ? ` · frugata ${tr[k]}` : ''}`;
    return `<button data-st="${k}" class="${k === qui ? 'qui' : ''}">${esc(s.n)}<span class="seg">${seg}</span><span>${pall}</span></button>`;
  };
  return `<div class="mappa" style="grid-template-columns:repeat(4,1fr)"><div class="piano">Primo piano</div>${b('studio')}${b('musica')}${b('camera')}${b('galleria')}</div>
    <div class="mappa" style="grid-template-columns:repeat(3,1fr)"><div class="piano">Piano terra</div>${b('biliardo')}<button class="finto"></button>${b('cucina')}${b('biblioteca')}${b('salone')}${b('pranzo')}${b('serra')}</div>
    <p class="piccolo tenue">Tende <span class="tenda" style="background:#4d7acc"></span> azzurre: la stanza dà sul lago. <span class="tenda" style="background:#b32424"></span> Rosse: non dà sul lago.</p>`;
}

function vistaIndaga() {
  let h = barraPortata();
  if (novita.length) {
    h += novita.map((r, j) => `<div class="box oro"><span class="etichetta">${r.t === 'cerca' ? 'Hai perquisito ' + esc(STANZE[r.st]?.n || '') : 'Risposta di ' + esc(nomeG(r.a))}</span>
      ${r.t !== 'cerca' ? `<p class="tenue piccolo">${esc(r.q)}</p>` : ''}<p class="racconto">${r.t !== 'cerca' ? '«' + esc(r.testo) + '»' : esc(r.testo)}</p>
      <button class="secondario" data-k="visto" data-v="${j}">Annotato nel taccuino</button></div>`).join('');
  }
  if (S.fase === 'storia') return h + '<div class="box centro"><p class="racconto">L\'indagine comincia con l\'antipasto. Intanto leggi bene la tua storia e il tuo pomeriggio.</p></div>';
  const az = mio?.az ?? 0;
  (mio?.attese || []).forEach((a) => { h += `<div class="box piccolo tenue">Aspetti la risposta di <b>${esc(nomeG(a.a))}</b>: «${esc(a.q)}»</div>`; });
  if (az <= 0) return h + '<div class="box centro"><p class="racconto">Hai finito le azioni di questa portata. Mangia, ascolta, osserva... e prepara le domande per la prossima.</p></div>';
  if (sub === '') {
    h += `<div class="riga"><button class="grande" data-sub="cerca">Perquisisci</button><button class="grande" data-sub="chiedi">Interroga</button></div>
      <p class="piccolo tenue centro">Ogni perquisizione o domanda costa un'azione.</p>`;
  } else if (sub === 'cerca') {
    h += `<div class="box"><h3>Quale stanza perquisisci?</h3>${mappa()}<button class="secondario" data-sub="">Indietro</button></div>`;
  } else if (sub === 'chiedi') {
    h += '<div class="box"><h3>Chi interroghi?</h3><div class="elenco-d">';
    giocatori().forEach((g, i) => {
      if (i === io) return;
      h += `<button data-a="${i}" class="${sel.a === i ? 'si' : ''}"><div class="persona">${pallino(i)}<div>${esc(g.nome)}<small>${esc(g.pg)}, ${esc(g.titolo)}</small></div></div></button>`;
    });
    h += '</div></div>';
    if (sel.a >= 0) {
      h += '<div class="box"><h3>Che cosa chiedi?</h3><div class="elenco-d">';
      for (const d of DOMANDE) h += `<button data-q="${d.k}" class="${sel.q === d.k ? 'si' : ''}">${esc(d.t)}</button>`;
      h += '</div>';
      const d = DOMANDE.find((x) => x.k === sel.q);
      if (d?.ora) h += `<h3 style="margin-top:12px">A che ora?</h3><div class="scelte">${ORE.map((o) => `<button data-h="${o}" class="${sel.h === o ? 'si' : ''}">${o}:00</button>`).join('')}</div>`;
      h += '</div>';
    }
    const pronta = sel.a >= 0 && sel.q && (!DOMANDE.find((x) => x.k === sel.q)?.ora || sel.h);
    h += `<button class="grande" data-k="chiedi" ${pronta && !inviando ? '' : 'disabled'}>Fai la domanda</button><button class="secondario" data-sub="" style="margin-top:8px;width:100%">Indietro</button>`;
  }
  return h;
}

// ------------------------------------------------------------------ la piantina ora per ora
let oraVilla = 14;
let stanzaNota = '';
function chiaveVilla() { return 'ub_villa_' + codice + '_' + seat; }
function noteVilla() { try { return JSON.parse(localStorage.getItem(chiaveVilla()) || '{}'); } catch (e) { return {}; } }
function breve(i) {
  if (i === 'conte') return 'Conte';
  const p = pgG(i).replace(/^Don /, '');
  return p.split(' ')[0];
}

// tutti i fatti noti: dall'inizio (il tuo pomeriggio, chi hai visto, il personale) e dalle risposte e perquisizioni
function tuttiFatti() {
  const l = (mio?.fatti || []).slice();
  for (const r of (mio?.reg || [])) {
    if (!r.f) continue;
    l.push(Object.assign({}, r.f, { f: r.t === 'cerca' ? 'personale' : 'detto', da: r.a }));
  }
  return l;
}

// per un'ora: stanza -> [{chi, f}], stanze vuote, gruppi senza luogo, contraddizioni
function quadroOra(h) {
  const st = {};
  const vuote = new Set();
  const gruppi = [];
  const dove = {};   // persona -> Set di stanze
  const metti = (k, chi, f) => {
    st[k] = st[k] || [];
    const g = st[k].find((x) => x.chi === chi);
    const peso = { tu: 4, visto: 3, personale: 3, detto: 2, dedotto: 1, nota: 0 };
    if (g) { if (peso[f] > peso[g.f]) g.f = f; return; }
    st[k].push({ chi, f });
    if (chi !== 'conte') { (dove[chi] = dove[chi] || new Set()).add(k); }
  };
  const fatti = tuttiFatti().filter((x) => x.h === h);
  for (const x of fatti) {
    if (x.st) {
      if (x.vuota) vuote.add(x.st);
      for (const c of (x.chi || [])) metti(x.st, c, x.f);
      if (x.conte) metti(x.st, 'conte', x.f);
    } else if ((x.chi || []).length) {
      gruppi.push(x);
    }
  }
  // chi era insieme: se di uno si sa la stanza, anche gli altri erano lì
  for (const gr of gruppi) {
    const noto = gr.chi.find((c) => dove[c] && dove[c].size === 1);
    if (noto !== undefined) {
      const k = [...dove[noto]][0];
      for (const c of gr.chi) metti(k, c, c === gr.da ? 'detto' : 'dedotto');
      if (gr.conte) metti(k, 'conte', 'dedotto');
    }
  }
  // le tue annotazioni
  const nv = noteVilla();
  for (const k of Object.keys(STANZE)) for (const c of (nv[h + ':' + k] || [])) metti(k, c, 'nota');
  const contrad = Object.keys(dove).filter((c) => dove[c].size > 1).map(Number);
  return { st, vuote, gruppi, dove, contrad };
}

function chip(c, f, conflitto) {
  const col = c === 'conte' ? '#111' : COLORI[c % 12];
  return `<span class="chip f-${f}${conflitto ? ' conflitto' : ''}" style="--c:${col}">${esc(breve(c))}</span>`;
}

function vistaVilla() {
  const q = quadroOra(oraVilla);
  let h = `<div class="box oro"><h2>La villa, ora per ora</h2><p class="piccolo tenue">Chi era dove secondo ciò che sai. Tocca una stanza per annotare tu chi c'era.</p>
    <div class="scelte">${ORE.map((o) => `<button data-ov="${o}" class="${o === oraVilla ? 'si' : ''}">${o}:00</button>`).join('')}</div></div>`;
  const cella = (k) => {
    const l = (q.st[k] || []).slice().sort((a, b) => (a.chi === 'conte' ? -1 : 0) - (b.chi === 'conte' ? -1 : 0));
    const s = STANZE[k];
    return `<button data-vs="${k}" class="cella${q.vuote.has(k) ? ' vuota' : ''}"><span class="nome-st">${esc(s.n)}</span>
      <span class="seg">${s.c ? 'camino · ' : ''}<span class="tenda" style="background:${s.l ? '#4d7acc' : '#b32424'}"></span></span>
      <span class="chips">${l.map((x) => chip(x.chi, x.f, q.contrad.includes(x.chi))).join('')}${q.vuote.has(k) && !l.length ? '<span class="tenue piccolo">nessuno</span>' : ''}</span></button>`;
  };
  h += `<div class="mappa villa" style="grid-template-columns:repeat(4,1fr)"><div class="piano">Primo piano</div>${cella('studio')}${cella('musica')}${cella('camera')}${cella('galleria')}</div>
    <div class="mappa villa" style="grid-template-columns:repeat(3,1fr)"><div class="piano">Piano terra</div>${cella('biliardo')}<div class="atrio">Atrio</div>${cella('cucina')}${cella('biblioteca')}${cella('salone')}${cella('pranzo')}${cella('serra')}</div>`;
  if (q.contrad.length) h += `<div class="avviso">Contraddizione alle ${oraVilla}:00: ${q.contrad.map((c) => esc(pgG(c))).join(', ')} ${q.contrad.length > 1 ? 'risultano' : 'risulta'} in due stanze diverse. Qualcuno mente!</div>`;
  const ignoti = giocatori().map((g, i) => i).filter((i) => !q.dove[i]);
  h += `<div class="box"><h3>Non sai dove fosse</h3><div class="chips">${ignoti.length ? ignoti.map((i) => chip(i, 'tu', false)).join('') : '<span class="tenue piccolo">Sai dove erano tutti.</span>'}</div>`;
  const senza = q.gruppi.filter((g) => !g.chi.some((c) => q.dove[c]));
  if (senza.length) h += `<h3 style="margin-top:10px">Insieme, non sai dove</h3>${senza.map((g) => `<div class="chips">${g.chi.map((c) => chip(c, 'detto', false)).join('')}${g.conte ? chip('conte', 'detto', false) : ''}</div>`).join('')}`;
  h += `<p class="piccolo tenue" style="margin-top:10px"><span class="chip f-tu" style="--c:#777">pieno</span> l'hai visto tu &nbsp; <span class="chip f-detto" style="--c:#777">tratteggio</span> te l'hanno detto &nbsp; <span class="chip f-nota" style="--c:#777">puntini</span> tua ipotesi</p></div>`;
  return h;
}

function foglioVilla() {
  if (!stanzaNota || scheda !== 'villa') return '';
  const nv = noteVilla();
  const sel = nv[oraVilla + ':' + stanzaNota] || [];
  const tutti = giocatori().map((g, i) => i).concat(['conte']);
  return `<div class="velo"><div class="foglio"><span class="etichetta">Alle ${oraVilla}:00</span><div class="domanda">${esc(STANZE[stanzaNota].n)}</div>
    <p class="piccolo tenue">Chi pensi che ci fosse? Tocca per aggiungere o togliere.</p>
    <div class="scelte">${tutti.map((c) => `<button data-nv="${c}" class="${sel.includes(c) ? 'si' : ''}">${esc(c === 'conte' ? 'Il Conte' : pgG(c))}</button>`).join('')}</div>
    <button class="grande" data-k="chiudivilla">Fatto</button></div></div>`;
}

function chiaveNote() { return 'ub_note_' + codice + '_' + seat; }
function note() { try { return JSON.parse(localStorage.getItem(chiaveNote()) || '{}'); } catch (e) { return {}; } }

function vistaTaccuino() {
  let h = '';
  const reg = (mio?.reg || []).slice().reverse();
  h += '<div class="box oro"><h2>Taccuino</h2>';
  if (!reg.length) h += '<p class="tenue piccolo">Qui finiscono le risposte che ricevi e ciò che trovi nelle stanze.</p>';
  for (const r of reg) {
    let chi = '';
    if (r.t === 'cerca') chi = 'Perquisizione: ' + (STANZE[r.st]?.n || '');
    else if (r.t === 'risposta') chi = nomeG(r.a) + ' risponde a «' + r.q + '»';
    else chi = 'Hai risposto a ' + nomeG(r.a) + ': «' + r.q + '»';
    h += `<div class="voce"><div class="chi">${esc(chi)}</div><div class="tx">${r.t === 'cerca' ? esc(r.testo) : '«' + esc(r.testo) + '»'}</div></div>`;
  }
  h += '</div>';
  if (mio?.sch?.sai) h += `<details class="box"><summary>Cosa sapevi dall'inizio</summary>${mio.sch.sai.map((t) => `<p class="racconto">${esc(t)}</p>`).join('')}</details>`;
  // griglia di deduzione
  const n = note();
  const riga = (id, testo) => {
    const v = n[id] || '';
    const seg = v === 'x' ? '<span class="s-x">NO</span>' : v === 'ok' ? '<span class="s-ok">SÌ</span>' : v === 'q' ? '<span class="s-q">?</span>' : '';
    return `<tr class="${v}" data-n="${id}"><td>${testo}</td><td class="segno">${seg}</td></tr>`;
  };
  h += '<div class="box"><h3>Indagini</h3><p class="piccolo tenue">Tocca una riga per segnare: NO, SÌ, forse.</p><table class="griglia">';
  h += '<tr><td colspan="2" class="etichetta">Sospettati</td></tr>';
  giocatori().forEach((g, i) => { h += riga('c' + i, `${pallino(i)}${esc(g.pg)} <span class="tenue piccolo">(${esc(g.nome)})</span><br><span class="tenue piccolo">${esc(g.tratti)}</span>`); });
  h += '<tr><td colspan="2" class="etichetta">Armi</td></tr>';
  for (const k of Object.keys(ARMI)) h += riga('a' + k, esc(ARMI[k]));
  h += '<tr><td colspan="2" class="etichetta">Stanze</td></tr>';
  for (const k of Object.keys(STANZE)) { const s = STANZE[k]; h += riga('s' + k, `${esc(s.n)} <span class="tenue piccolo">${s.p ? 'primo piano' : 'piano terra'}${s.c ? ', camino' : ''}${s.l ? ', sul lago' : ''}</span>`); }
  h += '<tr><td colspan="2" class="etichetta">Ora del delitto</td></tr>';
  for (const o of ORE_DELITTO) h += riga('o' + o, `dalle ${o} alle ${o + 1}`);
  return h + '</table></div>';
}

function vistaAccusa() {
  let h = barraPortata();
  if (!acc) { try { acc = JSON.parse(localStorage.getItem(chiaveLoc('acc')) || '{}'); } catch (e) { acc = {}; } }
  if (mio?.acc && Object.keys(mio.acc).length) {
    const a = mio.acc;
    return h + `<div class="box oro centro"><h2>Accusa consegnata</h2><p class="racconto">${esc(pgG(a.c))}, con ${esc((ARMI[a.a] || '').toLowerCase())}, ${esc(STANZE[a.s]?.n || '')}, dalle ${a.o} alle ${a.o + 1}.</p><p class="tenue">Ora aspetta la mezzanotte.</p></div>`;
  }
  h += '<div class="box oro"><h2>La tua accusa</h2><p class="piccolo tenue">Scegli con calma: non si torna indietro.</p></div>';
  h += '<div class="box"><h3>Chi è stato?</h3><div class="elenco-d">';
  giocatori().forEach((g, i) => { h += `<button data-ac="c" data-v="${i}" class="${acc.c === i ? 'si' : ''}"><div class="persona">${pallino(i)}<div>${esc(g.pg)}<small>${esc(g.nome)}</small></div></div></button>`; });
  h += '</div></div><div class="box"><h3>Con quale arma?</h3><div class="scelte">';
  for (const k of Object.keys(ARMI)) h += `<button data-ac="a" data-v="${k}" class="${acc.a === k ? 'si' : ''}">${esc(ARMI[k])}</button>`;
  h += '</div></div><div class="box"><h3>In quale stanza?</h3><div class="scelte">';
  for (const k of Object.keys(STANZE)) h += `<button data-ac="s" data-v="${k}" class="${acc.s === k ? 'si' : ''}">${esc(STANZE[k].n)}</button>`;
  h += '</div></div><div class="box"><h3>A che ora?</h3><div class="scelte">';
  for (const o of ORE_DELITTO) h += `<button data-ac="o" data-v="${o}" class="${acc.o === o ? 'si' : ''}">dalle ${o} alle ${o + 1}</button>`;
  const pronta = acc.c !== undefined && acc.a && acc.s && acc.o;
  return h + `</div></div><button class="grande" data-k="accusa" ${pronta && !inviando ? '' : 'disabled'}>Consegna l'accusa</button>`;
}

function vistaFine() {
  const s = S.pub?.sol;
  const e = S.pub?.esito;
  if (!s) return '<div class="box">Mezzanotte...</div>';
  let h = `<div class="box rosso"><h2>La verità</h2><p class="racconto">${esc(s.racconto)}</p></div>`;
  const p = e?.punti?.find((x) => x.i === io);
  if (p) {
    const io_colp = s.c === io;
    let msg = '';
    if (io_colp && S.pub.modo === 'sa') msg = e.vince_colpevole ? 'Eri tu, e l\'hai fatta franca!' : 'Eri tu... e ti hanno smascherato.';
    else if (io_colp) msg = 'Eri tu, ma non lo sapevi nemmeno tu.';
    else msg = p.det.c ? 'Hai smascherato l\'assassino!' : 'Non hai indovinato il colpevole.';
    h += `<div class="box oro centro"><h2>${esc(msg)}</h2><p class="racconto">${p.p} ${p.p === 1 ? 'punto' : 'punti'}</p></div>`;
  }
  if (e?.classifica) {
    h += '<div class="box"><h3>Classifica</h3>';
    for (const c of e.classifica) h += `<div class="voce">${pallino(c.i)}${esc(nomeG(c.i))} <span class="tenue">(${esc(pgG(c.i))})</span> <b style="float:right">${c.p}</b></div>`;
    h += '</div>';
  }
  return h;
}

function foglioDomanda() {
  const d = (mio?.domande || []).find((x) => !risposte[x.id]);
  if (!d) return '';
  const colp = (d.op || []).some((o) => o.v === false);
  return `<div class="velo"><div class="foglio"><span class="conto">${Math.max(0, d.resta)} s</span>
    <span class="etichetta">${esc(nomeG(d.da))} ti chiede</span><div class="domanda">«${esc(d.q)}»</div>
    <p class="piccolo tenue">${colp ? 'Puoi dire la verità o mentire. Attento alle contraddizioni!' : 'Devi dire la verità: scegli la risposta.'}</p>
    <div class="risposte">${d.op.map((o, j) => `<button data-r="${d.id}" data-o="${j}">${colp ? `<span class="tag ${o.v ? 'vero' : 'bugia'}">${o.v ? 'verità' : 'bugia'}</span>` : ''}${esc(o.t)}</button>`).join('')}</div></div></div>`;
}

function collega() {
  app.querySelectorAll('[data-sub]').forEach((b) => b.onclick = () => { sub = b.dataset.sub; if (sub === 'chiedi') sel = { a: -1, q: '', h: 0 }; disegna(); });
  app.querySelectorAll('[data-st]').forEach((b) => b.onclick = async () => {
    if (inviando) return;
    inviando = true; suona('tocca');
    await atto('cerca', b.dataset.st).catch(() => {});
    sub = ''; inviando = false; disegna();
  });
  app.querySelectorAll('[data-a]').forEach((b) => b.onclick = () => { sel.a = Number(b.dataset.a); disegna(); });
  app.querySelectorAll('[data-q]').forEach((b) => b.onclick = () => { sel.q = b.dataset.q; disegna(); });
  app.querySelectorAll('[data-h]').forEach((b) => b.onclick = () => { sel.h = Number(b.dataset.h); disegna(); });
  app.querySelectorAll('[data-ac]').forEach((b) => b.onclick = () => {
    const k = b.dataset.ac; acc[k] = (k === 'c' || k === 'o') ? Number(b.dataset.v) : b.dataset.v;
    localStorage.setItem(chiaveLoc('acc'), JSON.stringify(acc)); disegna();
  });
  app.querySelectorAll('[data-r]').forEach((b) => b.onclick = async () => {
    const id = Number(b.dataset.r);
    risposte[id] = true; suona('carta');
    disegna();
    await atto('rispondi', JSON.stringify({ id, o: Number(b.dataset.o) })).catch(() => { delete risposte[id]; });
  });
  app.querySelectorAll('[data-ov]').forEach((b) => b.onclick = () => { oraVilla = Number(b.dataset.ov); disegna(); });
  app.querySelectorAll('[data-vs]').forEach((b) => b.onclick = () => { stanzaNota = b.dataset.vs; disegna(); });
  app.querySelectorAll('[data-nv]').forEach((b) => b.onclick = () => {
    const nv = noteVilla(); const k = oraVilla + ':' + stanzaNota;
    const c = b.dataset.nv === 'conte' ? 'conte' : Number(b.dataset.nv);
    const l = nv[k] || [];
    nv[k] = l.includes(c) ? l.filter((x) => x !== c) : l.concat([c]);
    localStorage.setItem(chiaveVilla(), JSON.stringify(nv)); disegna();
  });
  app.querySelectorAll('[data-n]').forEach((r) => r.onclick = () => {
    const n = note(); const id = r.dataset.n;
    n[id] = { '': 'x', x: 'ok', ok: 'q', q: '' }[n[id] || ''];
    localStorage.setItem(chiaveNote(), JSON.stringify(n)); disegna();
  });
  app.querySelectorAll('[data-k]').forEach((b) => b.onclick = async () => {
    const k = b.dataset.k;
    if (k === 'letto') { localStorage.setItem(chiaveLoc('letto'), '1'); atto('letto', '1'); suona('tocca'); disegna(); return; }
    if (k === 'chiudivilla') { stanzaNota = ''; disegna(); return; }
    if (k === 'visto') { novita.splice(Number(b.dataset.v), 1); disegna(); return; }
    if (k === 'chiedi') {
      inviando = true; suona('tocca');
      await atto('chiedi', JSON.stringify({ a: sel.a, q: sel.q, h: sel.h || 0 })).catch(() => {});
      inviando = false; sub = ''; sel = { a: -1, q: '', h: 0 }; disegna(); return;
    }
    if (k === 'accusa') {
      inviando = true; suona('turno');
      await atto('accusa', JSON.stringify(acc)).catch(() => {});
      inviando = false; disegna();
    }
  });
}

// ------------------------------------------------------------------ disegno e aggiornamenti
function disegnaDaRete() {
  if (Date.now() - toccatoAlle < 450) {
    clearTimeout(ridisegnoInAttesa);
    ridisegnoInAttesa = setTimeout(disegnaDaRete, 460);
    return;
  }
  disegna();
}

function disegna() {
  ultimoHtml = ultimoHtml && app.querySelector('.schede') ? ultimoHtml : '';
  if (!rete) { app.innerHTML = `${testata()}<div class="corpo"><div class="box centro">Collegamento alla villa...</div></div>`; return; }
  if (seat < 0) { if (!app.querySelector('#nome')) schermataNome(); return; }
  if (!S) { app.innerHTML = `${testata()}<div class="corpo"><div class="box centro">Collegamento alla villa...</div></div>`; return; }
  if (S.fase === 'sala') { sala(); return; }
  io = S.sedi && S.sedi[String(seat)] !== undefined ? S.sedi[String(seat)] : -1;
  if (io < 0) { app.innerHTML = `${testata()}<div class="corpo"><div class="box centro"><p class="racconto">La cena è cominciata senza di te. Goditi lo spettacolo sulla TV!</p></div></div>`; return; }
  const y = app.querySelector('.corpo')?.scrollTop || 0;
  corpoPartita();
  const c = app.querySelector('.corpo');
  if (c) c.scrollTop = y;
}

async function nuovoStato(v) {
  let s = null;
  try { s = typeof v === 'string' ? JSON.parse(v) : null; } catch (e) { s = null; }
  if (!s) return;
  if (s.v !== undefined && s.v === versioneVista) return;
  versioneVista = s.v;
  S = s;
  if (S.fase === 'sala') mio = null;
  disegnaDaRete();
}

// il mio segreto arriva velato e compresso nel ramo labels/<posto>
let segVisto = '';
let ascoltoSeg = null;
let segPosto = -1;
function ascoltaSegreto() {
  if (seat === segPosto) return;
  if (ascoltoSeg) { try { ascoltoSeg(); } catch (e) { /* ok */ } }
  segPosto = seat;
  ascoltoSeg = null;
  if (seat < 0) return;
  ascoltoSeg = rete.on(`${RADICE}/${codice}/labels/${seat}`, async (t) => {
    if (typeof t !== 'string' || !t) return;
    if (t === segVisto) return;
    segVisto = t;
    try {
      const testo = await svelaGz(t, chiave());
      if (segVisto !== t) return;
      const prima = mio;
      mio = JSON.parse(testo);
      aggiornaNovita(prima);
    } catch (e) { console.warn(e); }
    disegnaDaRete();
  });
}

function aggiornaNovita(prima) {
  const reg = mio?.reg || [];
  if (visti < 0) visti = Number(localStorage.getItem(chiaveLoc('visti')) || '0');
  const ultimo = reg.length ? (reg[reg.length - 1].n || 0) : 0;
  if (ultimo < visti) visti = 0;   // nuova partita nella stessa stanza
  const nuove = reg.filter((r) => (r.n || 0) > visti && (r.t === 'cerca' || r.t === 'risposta'));
  if (ultimo > visti) {
    if (nuove.some((r) => r.t === 'risposta')) suona('si');
    novita = novita.concat(nuove).slice(-4);
    visti = ultimo;
    localStorage.setItem(chiaveLoc('visti'), String(visti));
  }
  const dom = (mio?.domande || []).filter((x) => !risposte[x.id]);
  if (dom.length && (!prima || !(prima.domande || []).some((x) => x.id === dom[0].id))) { suona('turno'); try { navigator.vibrate?.(200); } catch (e) { /* ok */ } }
}

async function avvia() {
  if (codice.length !== 4) { schermataCodice(); return; }
  disegna();
  try {
    const r = creaRete();
    uid = await r.init();
    rete = r;
  } catch (e) {
    schermataCodice('Non riesco a collegarmi: controlla la connessione e riprova.');
    return;
  }
  const host = await rete.get(`${RADICE}/${codice}/host`).catch(() => null);
  if (!host) { codice = ''; schermataCodice('Villa non trovata: controlla il codice sulla TV.'); return; }
  rete.on(`${RADICE}/${codice}/seats`, (v) => {
    posti = v || {};
    let trovato = -1;
    for (const k of Object.keys(posti)) if (posti[k]?.uid === uid) trovato = Number(k);
    if (trovato >= 0 && nome === '') nome = posti[trovato].name || '';
    if (trovato !== seat) { seat = trovato; ascoltaSegreto(); disegna(); }
  });
  rete.on(`${RADICE}/${codice}/game`, (v) => { nuovoStato(v); });
  document.addEventListener('pointerdown', sbloccaAudio, { once: true });
  document.addEventListener('pointerdown', () => { toccatoAlle = Date.now(); }, { capture: true });
  // il conto alla rovescia delle domande
  setInterval(() => {
    const d = (mio?.domande || []).find((x) => !risposte[x.id]);
    if (d) { d.resta = Math.max(0, d.resta - 1); const c = app.querySelector('.conto'); if (c) c.textContent = d.resta + ' s'; }
  }, 1000);
}
avvia();
