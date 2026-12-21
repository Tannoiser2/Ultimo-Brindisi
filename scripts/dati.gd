class_name Dati
extends RefCounted
## Contenuti fissi del gioco: la villa, i personaggi, le armi, i moventi, i segreti, le portate.
## Tutto il testo narrativo nasce da qui (il generatore in caso.gd sceglie e combina).

const TITOLO := "L'Ultimo Brindisi"
const SOTTOTITOLO := "Delitto a Villa Ombrosa"
const DATA := "31 dicembre 1929"
const VITTIMA := "il conte Ottavio Valdarno"
const VITTIMA_BREVE := "il Conte"

## ore del pomeriggio raccontate nelle schede (ogni ora vale da hh:00 a hh:59)
const ORE := [14, 15, 16, 17, 18]

## portate della cena: la prima è l'aperitivo (si legge la storia), poi i round d'indagine, poi la mezzanotte
const PORTATE := [
	{"nome": "Aperitivo", "testo": "Leggete la vostra storia. Nessuno parli ancora del delitto!"},
	{"nome": "Antipasto", "testo": "Si comincia a indagare."},
	{"nome": "Primo", "testo": "Le domande si fanno più scomode."},
	{"nome": "Secondo", "testo": "Qualcuno sta mentendo."},
	{"nome": "Dolce", "testo": "Ultime indagini prima della mezzanotte."},
	{"nome": "Mezzanotte", "testo": "È l'ora dell'accusa."},
]

## La villa. piano: 0 terra, 1 primo. camino / lago: attributi usati dagli indizi.
## x, z, w, d: posizione e misure sul plastico 3D (metri). png: chi del personale vi si trova.
const STANZE := {
	"salone": {"nome": "Salone", "art": "nel", "piano": 0, "camino": true, "lago": true, "x": 0.0, "z": 0.0, "w": 7.0, "d": 5.0, "png": "gastone", "colore": Color(0.55, 0.16, 0.16)},
	"pranzo": {"nome": "Sala da pranzo", "art": "nella", "piano": 0, "camino": false, "lago": true, "x": 6.0, "z": 0.0, "w": 5.0, "d": 5.0, "png": "", "colore": Color(0.42, 0.30, 0.16)},
	"biblioteca": {"nome": "Biblioteca", "art": "nella", "piano": 0, "camino": true, "lago": false, "x": -6.0, "z": 0.0, "w": 5.0, "d": 5.0, "png": "", "colore": Color(0.20, 0.30, 0.22)},
	"cucina": {"nome": "Cucina", "art": "in", "piano": 0, "camino": false, "lago": false, "x": 6.0, "z": -4.5, "w": 5.0, "d": 4.0, "png": "assunta", "colore": Color(0.62, 0.56, 0.44)},
	"serra": {"nome": "Serra", "art": "nella", "piano": 0, "camino": false, "lago": true, "x": -6.0, "z": 4.5, "w": 5.0, "d": 4.0, "png": "nando", "colore": Color(0.30, 0.44, 0.26)},
	"biliardo": {"nome": "Sala del biliardo", "art": "nella", "piano": 0, "camino": true, "lago": false, "x": -6.0, "z": -4.5, "w": 5.0, "d": 4.0, "png": "", "colore": Color(0.16, 0.30, 0.20)},
	"studio": {"nome": "Studio del Conte", "art": "nello", "piano": 1, "camino": true, "lago": true, "x": -6.75, "z": -10.5, "w": 4.5, "d": 5.0, "png": "", "colore": Color(0.36, 0.20, 0.12)},
	"camera": {"nome": "Camera padronale", "art": "nella", "piano": 1, "camino": true, "lago": false, "x": 2.25, "z": -10.5, "w": 4.5, "d": 5.0, "png": "", "colore": Color(0.46, 0.22, 0.32)},
	"galleria": {"nome": "Galleria dei ritratti", "art": "nella", "piano": 1, "camino": false, "lago": true, "x": 6.75, "z": -10.5, "w": 4.5, "d": 5.0, "png": "", "colore": Color(0.40, 0.34, 0.22)},
	"musica": {"nome": "Sala della musica", "art": "nella", "piano": 1, "camino": false, "lago": false, "x": -2.25, "z": -10.5, "w": 4.5, "d": 5.0, "png": "", "colore": Color(0.24, 0.24, 0.40)},
}
const ORDINE_STANZE := ["salone", "pranzo", "biblioteca", "cucina", "serra", "biliardo", "musica", "studio", "camera", "galleria"]

## il personale di servizio: non sono giocatori, li si «interroga» perquisendo la loro stanza
const PERSONALE := {
	"gastone": {"nome": "Gastone, il maggiordomo", "breve": "Gastone"},
	"assunta": {"nome": "Assunta, la cuoca", "breve": "Assunta"},
	"nando": {"nome": "Nando, il giardiniere", "breve": "Nando"},
}

## categorie d'arma (gli indizi del medico parlano di categoria)
const CATEGORIE := {
	"taglio": "un'arma da taglio",
	"botta": "un colpo con un oggetto pesante",
	"veleno": "un veleno",
	"fuoco": "un colpo d'arma da fuoco",
	"corda": "lo strangolamento",
}

const ARMI := {
	"tagliacarte": {"nome": "il tagliacarte d'argento", "breve": "Tagliacarte", "cat": "taglio", "casa": "studio"},
	"pugnale": {"nome": "il pugnale ornamentale", "breve": "Pugnale", "cat": "taglio", "casa": "galleria"},
	"forbici": {"nome": "le forbici da potatura", "breve": "Forbici", "cat": "taglio", "casa": "serra"},
	"attizzatoio": {"nome": "l'attizzatoio", "breve": "Attizzatoio", "cat": "botta", "casa": "salone"},
	"candelabro": {"nome": "il candelabro d'argento", "breve": "Candelabro", "cat": "botta", "casa": "pranzo"},
	"statuetta": {"nome": "la statuetta di bronzo", "breve": "Statuetta", "cat": "botta", "casa": "biblioteca"},
	"arsenico": {"nome": "l'arsenico per i topi", "breve": "Arsenico", "cat": "veleno", "casa": "cucina"},
	"laudano": {"nome": "la boccetta di laudano", "breve": "Laudano", "cat": "veleno", "casa": "camera"},
	"rivoltella": {"nome": "la rivoltella del Conte", "breve": "Rivoltella", "cat": "fuoco", "casa": "studio"},
	"cordone": {"nome": "il cordone delle tende", "breve": "Cordone", "cat": "corda", "casa": "musica"},
	"stecca": {"nome": "la stecca da biliardo", "breve": "Stecca", "cat": "botta", "casa": "biliardo"},
}
const ORDINE_ARMI := ["tagliacarte", "pugnale", "forbici", "attizzatoio", "candelabro", "statuetta", "stecca", "arsenico", "laudano", "rivoltella", "cordone"]

## come sapevi arrivare all'arma (frase dopo «Avevi a portata di mano ...»)
const ACCESSO := {
	"tagliacarte": "Il Conte ti aveva chiesto di aprirgli la posta con quel tagliacarte, stamattina, e sai che lo lascia sempre sulla scrivania dello studio.",
	"pugnale": "Ieri sera hai staccato dalla parete della galleria il pugnale ornamentale per ammirarlo: la vetrinetta non si chiude a chiave.",
	"forbici": "Nando il giardiniere ti ha prestato le sue forbici da potatura per tagliare una rosa: non le hai ancora restituite.",
	"attizzatoio": "Hai ravvivato tu il fuoco del salone dopo pranzo: l'attizzatoio era lì, a portata di mano.",
	"candelabro": "Hai aiutato Gastone ad apparecchiare per il cenone e hai maneggiato i candelabri d'argento della sala da pranzo.",
	"statuetta": "In biblioteca hai spostato la statuetta di bronzo per prendere un libro: pesa come un mattone.",
	"arsenico": "Sai che Assunta tiene l'arsenico per i topi nella credenza della cucina, sullo scaffale più alto.",
	"laudano": "Sai dove la Contessa tiene la boccetta di laudano: nel cassetto del comodino della camera padronale.",
	"rivoltella": "Sai che il Conte tiene una rivoltella carica nel secondo cassetto dello studio, e dove nasconde la chiave.",
	"cordone": "Hai notato che uno dei cordoni delle tende della sala della musica si sfila facilmente: l'hai provato tu stesso.",
	"stecca": "Hai giocato a biliardo dopo pranzo e conosci bene il peso della stecca col puntale d'ottone.",
}

## I personaggi (fino a 12). g: genere per gli accordi (m/f). moventi: chiavi in MOVENTI adatte.
const PERSONAGGI := [
	{"id": "livia", "nome": "Livia Valdarno", "titolo": "la Contessa", "g": "f", "ruolo": "la moglie del Conte, più giovane di lui di vent'anni", "moventi": ["eredita", "gelosia", "liberta"]},
	{"id": "edoardo", "nome": "Edoardo Valdarno", "titolo": "il nipote", "g": "m", "ruolo": "il nipote scapestrato del Conte, unico erede maschio", "moventi": ["eredita", "debito", "diseredato"]},
	{"id": "elena", "nome": "Elena Valdarno", "titolo": "la figlia", "g": "f", "ruolo": "la figlia del Conte, appena tornata da Parigi", "moventi": ["amore", "diseredato", "eredita"]},
	{"id": "mancuso", "nome": "Silvio Mancuso", "titolo": "il Dottore", "g": "m", "ruolo": "il medico di famiglia da trent'anni", "moventi": ["ricatto", "errore", "debito"]},
	{"id": "bassi", "nome": "Margherita Bassi", "titolo": "la segretaria", "g": "f", "ruolo": "la segretaria personale del Conte", "moventi": ["ricatto", "licenziata", "amore"]},
	{"id": "sforzini", "nome": "Arturo Sforzini", "titolo": "il Colonnello", "g": "m", "ruolo": "vecchio commilitone del Conte sul Carso", "moventi": ["onore", "vendetta", "debito"]},
	{"id": "ferraris", "nome": "Bianca Ferraris", "titolo": "la soprano", "g": "f", "ruolo": "celebre soprano della Scala, ospite d'onore per il concerto di mezzanotte", "moventi": ["ricatto", "amore", "carriera"]},
	{"id": "lanza", "nome": "Guido Lanza", "titolo": "l'Avvocato", "g": "m", "ruolo": "l'avvocato e notaio di fiducia del Conte", "moventi": ["truffa", "ricatto", "carriera"]},
	{"id": "anselmo", "nome": "Don Anselmo Rota", "titolo": "il Cappellano", "g": "m", "ruolo": "il cappellano della villa e confessore del Conte", "moventi": ["segreto", "onore", "vendetta"]},
	{"id": "rasi", "nome": "Ludovico Rasi", "titolo": "il Pittore", "g": "m", "ruolo": "il pittore che sta finendo il ritratto del Conte", "moventi": ["carriera", "amore", "debito"]},
	{"id": "moretti", "nome": "Ines Moretti", "titolo": "la governante", "g": "f", "ruolo": "la governante della villa, che conosce ogni stanza e ogni chiave", "moventi": ["licenziata", "vendetta", "segreto"]},
	{"id": "galli", "nome": "Ettore Galli", "titolo": "il Socio", "g": "m", "ruolo": "il socio d'affari del Conte nelle filande di Como", "moventi": ["truffa", "debito", "carriera"]},
]

## moventi: testo (seconda persona) e voce (pettegolezzo in terza persona, per gli altri)
const MOVENTI := {
	"eredita": {"breve": "L'eredità", "testo": "Il Conte stava per cambiare il testamento: alla mezzanotte avrebbe annunciato che l'eredità andava in beneficenza. Con lui morto prima dell'annuncio, il vecchio testamento resta valido e tu erediti una fortuna.", "voce": "con il vecchio testamento eredita una fortuna"},
	"gelosia": {"breve": "La gelosia", "testo": "Hai scoperto che il Conte ha un'amante e che questa sera l'ha invitata qui, sotto il tuo tetto. L'umiliazione ti brucia ancora.", "voce": "aveva scoperto un tradimento del Conte"},
	"liberta": {"breve": "La libertà", "testo": "Il Conte ti tiene in gabbia da anni e ha giurato che non ti concederà mai la separazione. Da morto, invece...", "voce": "voleva liberarsi del Conte a ogni costo"},
	"debito": {"breve": "Il debito", "testo": "Devi al Conte una somma enorme, perduta al tavolo da gioco di Sanremo. Ti ha dato tempo fino a Capodanno: domani esige il pagamento, o la denuncia.", "voce": "doveva al Conte una somma enorme"},
	"diseredato": {"breve": "La diseredazione", "testo": "Stamattina il Conte ti ha detto in faccia che ti avrebbe diseredato prima della fine dell'anno, per una lite che non vuoi ricordare.", "voce": "stava per essere diseredato dal Conte"},
	"amore": {"breve": "L'amore negato", "testo": "Ami una persona che il Conte disprezza, e lui ha giurato di rovinarvi entrambi se non la lasci entro stanotte.", "voce": "aveva un amore che il Conte voleva distruggere"},
	"ricatto": {"breve": "Il ricatto", "testo": "Il Conte possedeva lettere che possono distruggere la tua reputazione e ti ricattava da mesi. Stasera ha alzato il prezzo.", "voce": "era ricattato dal Conte con certe lettere"},
	"errore": {"breve": "L'errore nascosto", "testo": "Anni fa un tuo errore costò la vita a un paziente. Il Conte lo sapeva e minacciava di raccontarlo all'Ordine.", "voce": "nascondeva una colpa che il Conte conosceva"},
	"licenziata": {"breve": "Il licenziamento", "testo": "Il Conte ti ha annunciato che dopo le feste sarai cacciato senza referenze, dopo anni di servizio fedele.", "voce": "stava per essere cacciato dal Conte"},
	"onore": {"breve": "L'onore", "testo": "Il Conte ha diffuso in paese una calunnia sul tuo conto che ti ha coperto di vergogna. L'onore, per te, vale più della vita.", "voce": "era stato infangato pubblicamente dal Conte"},
	"vendetta": {"breve": "La vendetta", "testo": "Il Conte, anni fa, ha rovinato la tua famiglia con un raggiro. Hai accettato l'invito solo per guardarlo negli occhi.", "voce": "covava una vecchia vendetta contro il Conte"},
	"carriera": {"breve": "La carriera", "testo": "Il Conte poteva fare e disfare la tua carriera con una telefonata, e stasera ti ha fatto capire che l'avrebbe distrutta.", "voce": "rischiava la carriera per colpa del Conte"},
	"truffa": {"breve": "La truffa", "testo": "Da anni sottrai denaro dai conti del Conte. Stamattina lui ha chiesto di vedere i registri: domani avrebbe scoperto tutto.", "voce": "aveva le mani nei conti del Conte"},
	"segreto": {"breve": "Il segreto", "testo": "Il Conte ha scoperto un segreto del tuo passato che nessuno deve conoscere e stasera voleva rivelarlo a tutti durante il brindisi.", "voce": "aveva un segreto che il Conte voleva rivelare"},
}

## segreti imbarazzanti (perché eri da solo in una stanza): l'innocente può tacere su quell'ora
const SEGRETI := [
	{"testo": "stavi frugando di nascosto nei cassetti alla ricerca di una lettera che ti riguarda", "traccia": "Un cassetto è stato forzato con delicatezza, e qualcuno ha rimesso le carte in ordine sbagliato."},
	{"testo": "ti eri chiuso lì per bere di nascosto una bottiglia di Barolo del 1899", "traccia": "Dietro una tenda c'è una bottiglia di Barolo del 1899 quasi vuota e un solo bicchiere."},
	{"testo": "scrivevi una lettera d'amore che nessuno deve leggere", "traccia": "Nel cestino c'è una brutta copia strappata: «...amore mio, dopo stanotte...». Niente firma."},
	{"testo": "ti eri nascosto per piangere, dopo una telefonata da Milano", "traccia": "Su una poltrona c'è un fazzoletto ricamato, ancora umido."},
	{"testo": "fumavi di nascosto, perché hai promesso a tutti di aver smesso", "traccia": "Sul davanzale c'è un mucchietto di cenere, e la finestra è stata socchiusa per far uscire il fumo."},
	{"testo": "contavi il denaro vinto a carte che hai nascosto nella fodera della giacca", "traccia": "Per terra c'è un biglietto da cento lire stropicciato, finito sotto un mobile."},
	{"testo": "provavi un discorso per il brindisi, che vuoi tenere per fare colpo", "traccia": "Su un tavolino c'è un foglio con un discorso pieno di cancellature: «Cari amici, quest'anno...»."},
	{"testo": "aspettavi un appuntamento galante che non si è mai presentato", "traccia": "Su un vaso c'è un garofano rosso con un biglietto: «Alle quattro, qui». Il garofano è appassito."},
	{"testo": "cercavi il gioiello di famiglia che hai impegnato al Monte di Pietà e che fingi di avere ancora", "traccia": "Un portagioie vuoto è stato aperto e richiuso in fretta: dentro c'è solo un velluto sgualcito."},
	{"testo": "dormivi della grossa: il punch del pranzo ti aveva steso", "traccia": "I cuscini di un divano sono schiacciati come se qualcuno ci avesse dormito a lungo."},
	{"testo": "telefonavi di nascosto al tuo agente di cambio a Milano", "traccia": "Accanto all'apparecchio c'è un foglietto con un numero di Milano e la scritta «vendere tutto»."},
	{"testo": "ricopiavi una ricetta segreta della cuoca, per un motivo che non confesseresti mai", "traccia": "C'è una macchia di farina e un mozzicone di matita, come se qualcuno avesse preso appunti in fretta."},
]

## tratti visibili di ogni personaggio (gli indizi della scientifica li usano)
const TRATTI := {
	"mancino": {"si": "è mancino", "no": "non è mancino", "nome_si": "Mancino", "nome_no": "Destro"},
	"fumatore": {"si": "fuma", "no": "non fuma", "nome_si": "Fuma", "nome_no": "Non fuma"},
	"occhiali": {"si": "porta gli occhiali", "no": "non porta gli occhiali", "nome_si": "Occhiali", "nome_no": "Senza occhiali"},
}
const CAPELLI := {"chiari": "capelli chiari", "scuri": "capelli scuri", "grigi": "capelli grigi"}

## frasi della scientifica per ogni tratto (vero per il colpevole)
const PROVE_TRATTI := {
	"mancino_si": "Il medico è sicuro: il colpo è stato inferto con la mano sinistra. Il colpevole è mancino.",
	"mancino_no": "Il medico è sicuro: il colpo è stato inferto con la mano destra. Il colpevole non è mancino.",
	"fumatore_si": "Vicino al corpo c'era un mozzicone di sigaretta ancora tiepido che nessuno del personale riconosce: il colpevole fuma.",
	"fumatore_no": "Il Conte detestava il fumo e nella stanza del delitto non c'è il minimo odore di tabacco: il colpevole non fuma, l'odore gli sarebbe rimasto addosso.",
	"occhiali_si": "Sul tappeto della stanza del delitto c'era una minuscola vite d'oro di una montatura d'occhiali: il colpevole porta gli occhiali.",
	"occhiali_no": "Nella colluttazione il Conte ha colpito il viso dell'assassino senza trovare occhiali: il colpevole non porta occhiali.",
	"capelli_chiari": "Fra le dita del Conte c'era un capello chiaro: il colpevole ha i capelli chiari.",
	"capelli_scuri": "Fra le dita del Conte c'era un capello scuro: il colpevole ha i capelli scuri.",
	"capelli_grigi": "Fra le dita del Conte c'era un capello grigio: il colpevole ha i capelli grigi.",
}

## colori delle pedine (uno per giocatore)
const COLORI := [
	Color(0.78, 0.15, 0.15), Color(0.16, 0.38, 0.78), Color(0.15, 0.58, 0.28), Color(0.85, 0.66, 0.12),
	Color(0.52, 0.22, 0.62), Color(0.90, 0.45, 0.10), Color(0.10, 0.60, 0.62), Color(0.85, 0.40, 0.60),
	Color(0.45, 0.30, 0.18), Color(0.55, 0.62, 0.15), Color(0.92, 0.92, 0.88), Color(0.25, 0.25, 0.28),
]
const NOMI_COLORI := ["rosso", "blu", "verde", "oro", "viola", "arancio", "turchese", "rosa", "marrone", "oliva", "avorio", "antracite"]

## offusca un testo con una chiave (uid + codice stanza): non è crittografia, serve solo a non lasciare i segreti in chiaro
static func vela(testo: String, chiave: String) -> String:
	var b := testo.to_utf8_buffer()
	var k := chiave.to_utf8_buffer()
	if k.is_empty():
		k = "x".to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 0xFF)
	return Marshalls.raw_to_base64(b)

static func svela(velato: String, chiave: String) -> String:
	var b := Marshalls.base64_to_raw(velato)
	var k := chiave.to_utf8_buffer()
	if k.is_empty():
		k = "x".to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 0xFF)
	return b.get_string_from_utf8()

## vela un testo compresso (gzip): i segreti dei telefoni restano piccoli
static func vela_gz(testo: String, chiave: String) -> String:
	var b := testo.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	var k := chiave.to_utf8_buffer()
	if k.is_empty():
		k = "x".to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 0xFF)
	return Marshalls.raw_to_base64(b)

## orario della cena per ogni portata
const ORARI_CENA := ["20:00", "20:45", "21:30", "22:30", "23:15", "23:55"]

static func nome_stanza(k: String) -> String:
	return STANZE[k]["nome"] if STANZE.has(k) else k

static func nel(k: String) -> String:
	## «nella Biblioteca», «nello Studio del Conte», «in Cucina»
	if not STANZE.has(k):
		return k
	var s: Dictionary = STANZE[k]
	return s["art"] + " " + s["nome"]

static func ora(h: int) -> String:
	return "%d:00" % h

static func fascia(h: int) -> String:
	return "dalle %d alle %d" % [h, h + 1]

static func acc(g: String, m: String, f: String) -> String:
	return f if g == "f" else m
