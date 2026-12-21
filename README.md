# L'Ultimo Brindisi — Delitto a Villa Ombrosa

Cena con delitto originale per il cenone di Capodanno, da 4 a 12 commensali (ideale 8-10).

*Villa Ombrosa, lago di Como, 31 dicembre 1929.* Il conte Ottavio Valdarno ha riunito parenti, amici e nemici per
San Silvestro: a mezzanotte avrebbe fatto «un annuncio che cambierà la vita di tutti». Alle 19:30 Gastone lo trova
morto nella darsena: è stato ucciso nel pomeriggio in una stanza della villa e trascinato fuori col buio. La neve ha
bloccato la strada, i Carabinieri arriveranno a mezzanotte. L'assassino è seduto a tavola.

## Come si gioca

- La **TV** (o l'iPad collegato alla TV) apre la villa: plastico 3D a due piani, QR code e codice di 4 lettere.
- Ogni commensale inquadra il QR col **telefono** e scrive il suo nome. Il padrone di casa sceglie la modalità e
  quante azioni per portata, poi «Si va a tavola».
- A ogni partita il programma genera un delitto nuovo e una storia diversa per ognuno: personaggio con tratti visibili
  (mancino, fuma, occhiali, capelli), **movente**, **arma** a portata di mano, **occasione** (un'ora senza alibi) e il
  **pomeriggio ora per ora** dalle 14 alle 19: dove eri, con chi, se c'era il Conte. Più qualcosa che sai: un indizio
  della scientifica, qualcuno visto di sfuggita, chi sapeva usare quale arma, un pettegolezzo.
- **Aperitivo**: si legge la storia. **Antipasto, Primo, Secondo, Dolce**: ognuno ha 2-4 azioni per portata.
  - *Perquisisci*: scegli una stanza sulla mappa del telefono, la pedina si sposta sulla TV e trovi ciò che c'è
    (indizi della scientifica, l'arma nascosta, le testimonianze del personale: Gastone nel Salone, Assunta in
    Cucina, Nando nella Serra; anche le tracce dei segreti degli innocenti, vere ma fuorvianti).
  - *Interroga*: scegli un commensale e una domanda (dove eri alle..., chi c'era con te alle..., quando hai visto il
    Conte, quale arma potevi procurarti, dimmi un indizio, chi altro aveva un motivo). Al telefono dell'interrogato
    arriva la domanda con le risposte possibili: gli innocenti devono dire la verità (possono tacere solo sull'ora del
    loro segreto); l'assassino vede anche le bugie, segnate come tali. Dopo 75 secondi risponde il telefono da solo.
- **Villa** (sul telefono): la piantina della casa ora per ora, dalle 14 alle 18. Si compila da sola con ciò che sai
  (il tuo pomeriggio pieno, chi hai visto, le testimonianze del personale, le risposte ricevute a tratteggio, chi era
  insieme a chi) e si completa toccando una stanza per annotare le tue ipotesi a puntini. Segnala chi non sai dove fosse
  e le contraddizioni (la stessa persona in due stanze alla stessa ora: qualcuno mente).
- **Mezzanotte**: ognuno accusa dal telefono (colpevole, arma, stanza, ora). La TV racconta il pomeriggio in un replay
  continuo, ora per ora, con le pedine e il Conte, il delitto e il corpo portato alla darsena; poi verità e classifica.

### Modalità

- **Sa di esserlo e mente**: un commensale è l'assassino, ha la sua «versione» per l'ora del delitto e può mentire su
  tutto. Vince se a mezzanotte non lo accusa più della metà degli altri.
- **Nessuno lo sa**: il punch era corretto col laudano, ognuno ha un'ora di buio. Tutti dicono la verità ma nessuno, nemmeno
  l'assassino, sa chi è stato: è deduzione pura alla Cluedo/Cryptid.
- **A sorpresa**: il gioco sceglie una delle due.

### Punteggio

3 punti per il colpevole, 1 ciascuno per arma, stanza e ora. All'assassino (se sa di esserlo) fino a 6 punti in
proporzione a quanti ha depistato.

## Il generatore del delitto

`scripts/caso.gd` costruisce soluzione, posizioni ora per ora, versione di comodo del colpevole, indizi e la loro
distribuzione; un risolutore controlla che, raccogliendo tutto (anche senza conoscere l'ora senza alibi di nessuno),
la soluzione sia **una sola**. Gli indizi usano cose che si vedono: tende azzurre per le stanze sul lago e rosse per le
altre, camini, piano terra o primo piano, tratti dei personaggi, categoria d'arma, orologio rotto, referto del dottore,
arma nascosta dove l'assassino è andato subito dopo.

## Struttura

- `scripts/dati.gd` villa, personaggi, armi, moventi, segreti, testi — `scripts/caso.gd` generatore e risolutore —
  `scripts/motore.gd` portate, azioni, domande, accusa, punteggi, schede dei telefoni — `scripts/villa.gd` plastico 3D e
  comandi (mouse; su iPad un dito sposta, due dita pizzico/rotazione/inclinazione) — `scripts/main.gd` la TV.
- `web/telefono.html`, `web/js/telefono.js`, `web/css/telefono.css` il taccuino del commensale; `web/js/ponte.js` e
  `web/js/rete.js` il collegamento con Firebase (progetto condiviso della ludoteca, radice `delitto`, regola comune).
  I segreti di ogni telefono viaggiano compressi e velati con la chiave del telefono.
- Prove: `tests/prova_caso.gd` (720 casi risolvibili), `tests/sim.gd` (partite automatiche), `tests/foto.gd`
  (schermate della TV), `tests/web.mjs` (TV + telefoni veri nel browser con `?rete=locale`).
- Parametri utili della TV: `?prova=8` aggiunge 8 ospiti di prova, `?rete=locale` prova tutto in schede dello stesso
  browser, `?noschermo` non va a schermo intero.

## Pubblicazione

Come gli altri giochi: workflow `Pubblica` solo a mano (Actions → Pubblica → Run workflow) o con un commit che contiene
`[pubblica]`; Godot 4.7 gl_compatibility, export web, poi GitHub Pages (e Cloudflare se ci sono i segreti).
