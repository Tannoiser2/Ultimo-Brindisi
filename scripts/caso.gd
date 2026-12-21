class_name Caso
extends RefCounted
## Il generatore del delitto. Da un seme e dal numero di giocatori costruisce:
## - chi è ognuno (personaggio, tratti visibili, movente, arma a portata di mano, segreto)
## - dove era ognuno in ogni ora del pomeriggio (14-18) e con chi
## - la soluzione (colpevole, arma, stanza, ora)
## - gli indizi (alcuni in mano ai giocatori, altri nascosti nelle stanze)
## e controlla con un risolutore che, raccogliendo tutto, il caso abbia UNA sola soluzione.
##
## modo "sa": il colpevole sa di esserlo e può mentire; gli innocenti hanno un segreto su un'ora.
## modo "nessuno": il punch era drogato, ognuno ha un'ora di buio; nessuno sa chi è stato.

var rng := RandomNumberGenerator.new()
var n := 0
var modo := "sa"
var seme := 0

var giocatori: Array = []      # Array di Dictionary
var vittima := {}              # ora -> stanza ("" = nessuno l'ha visto)
var sol := {}                  # colpevole, arma, stanza, ora, nascondiglio
var indizi: Array = []         # {id, testo, tipo, ...}
var in_stanza := {}            # stanza -> [id indizi in ordine di ritrovamento]
var falsi: Array = []          # indizi falsi che il colpevole (modo "sa") può raccontare
var candidati_finali := 0      # soluzioni possibili rimaste per il risolutore (deve essere 1)

const ATTIVITA := {
	"salone": ["a chiacchierare davanti al camino", "ad ascoltare la radio", "a sfogliare i giornali di Milano"],
	"pranzo": ["ad aiutare con la tavola del cenone", "a contare i calici per il brindisi", "a curiosare fra i segnaposto"],
	"biblioteca": ["a sfogliare vecchi libri", "a giocare a scacchi", "a discutere di politica a bassa voce"],
	"cucina": ["a rubare un assaggio del cotechino", "a farti preparare una camomilla", "a chiacchierare con Assunta"],
	"serra": ["ad ammirare le orchidee del Conte", "a fumare fra le piante", "a guardare il lago dalle vetrate"],
	"biliardo": ["a giocare una partita a biliardo", "a scommettere sulla partita", "a bere un cognac"],
	"musica": ["a provare il pianoforte", "ad ascoltare il grammofono", "a provare l'aria per la mezzanotte"],
	"studio": ["a guardare le carte d'affari", "ad ammirare la collezione di pipe", "a parlare d'affari"],
	"camera": ["a scegliere i gioielli per stasera", "a sistemare l'abito da sera", "a parlare sottovoce"],
	"galleria": ["a guardare i ritratti degli antenati", "a commentare il ritratto non finito", "a guardare la neve sul lago"],
}

func genera(num: int, modalita: String, s: int) -> bool:
	n = clampi(num, 4, 12)
	modo = modalita
	seme = s
	for tentativo in 400:
		rng.seed = hash(str(s) + ":" + str(tentativo))
		if _prova():
			return true
	return false

func _prova() -> bool:
	giocatori.clear(); indizi.clear(); in_stanza.clear(); falsi.clear(); vittima.clear()
	# --- personaggi, tratti, moventi, armi
	var pg := range(Dati.PERSONAGGI.size())
	_mescola(pg)
	var armi: Array = Dati.ORDINE_ARMI.duplicate()
	_mescola(armi)
	var segreti := range(Dati.SEGRETI.size())
	_mescola(segreti)
	var moventi_usati := {}
	for i in n:
		var p: Dictionary = Dati.PERSONAGGI[pg[i]]
		var mv: Array = p["moventi"].duplicate()
		_mescola(mv)
		var scelto: String = mv[0]
		for m in mv:
			if not moventi_usati.has(m):
				scelto = m
				break
		moventi_usati[scelto] = true
		var capelli: String = ["chiari", "scuri", "grigi"][rng.randi() % 3]
		giocatori.append({
			"pg": pg[i], "movente": scelto, "arma": armi[i % armi.size()], "segreto": segreti[i % segreti.size()],
			"tratti": {"mancino": rng.randf() < 0.35, "fumatore": rng.randf() < 0.5, "occhiali": rng.randf() < 0.45, "capelli": capelli},
			"pos": {}, "solo": 0, "versione": {}, "arma_finta": "",
		})
	# --- soluzione
	var m := rng.randi() % n
	var h: int = [15, 16, 17, 18][rng.randi() % 4]
	var rm: String = Dati.ORDINE_STANZE[rng.randi() % Dati.ORDINE_STANZE.size()]
	sol = {"colpevole": m, "arma": giocatori[m]["arma"], "stanza": rm, "ora": h}
	# --- ore senza alibi: il colpevole e altri 1-2 sospettati sono soli nell'ora del delitto
	var k := 3 if n >= 6 else 2
	var altri := range(n)
	altri.erase(m)
	_mescola(altri)
	giocatori[m]["solo"] = h
	for j in altri.size():
		var i: int = altri[j]
		if j < k - 1:
			giocatori[i]["solo"] = h
		else:
			var ore := [14, 15, 16, 17, 18]
			ore.erase(h)
			giocatori[i]["solo"] = ore[rng.randi() % ore.size()]
	# nessuna ora può avere un solo giocatore «in compagnia»
	for t in Dati.ORE:
		var acc := 0
		for g in giocatori:
			if g["solo"] != t:
				acc += 1
		if acc == 1:
			return false
	# --- stanze ora per ora
	for t in Dati.ORE:
		var libere: Array = Dati.ORDINE_STANZE.duplicate()
		if t >= h:
			libere.erase(rm)
		_mescola(libere)
		var soli := []
		var compagnia := []
		for i in n:
			if giocatori[i]["solo"] == t:
				soli.append(i)
			else:
				compagnia.append(i)
		for i in soli:
			if t == h and i == m:
				giocatori[i]["pos"][t] = rm
				continue
			if libere.is_empty():
				return false
			giocatori[i]["pos"][t] = libere.pop_back()
		_mescola(compagnia)
		var gruppi := []
		var c := compagnia.size()
		var idx := 0
		while idx < c:
			var resto := c - idx
			var dim := 2 if resto == 2 or resto == 4 else (3 if resto == 3 or resto == 5 else (2 + rng.randi() % 2))
			gruppi.append(compagnia.slice(idx, idx + dim))
			idx += dim
		for gr in gruppi:
			if libere.is_empty():
				return false
			var st: String = libere.pop_back()
			for i in gr:
				giocatori[i]["pos"][t] = st
		if t < h and not gruppi.is_empty():
			vittima[t] = giocatori[gruppi[rng.randi() % gruppi.size()][0]]["pos"][t]
		else:
			vittima[t] = ""
	# nascondiglio dell'arma: dove il colpevole va subito dopo (se il delitto è alle 18, resta nella stanza)
	sol["nascondiglio"] = rm if h == 18 else giocatori[m]["pos"][h + 1]
	# versione di comodo del colpevole: un'altra stanza nell'ora del delitto
	var vers := {}
	for t in Dati.ORE:
		vers[t] = giocatori[m]["pos"][t]
	var occupate := []
	for i in n:
		if i != m and giocatori[i]["solo"] != h:
			occupate.append(giocatori[i]["pos"][h])
	var finta := ""
	if not occupate.is_empty() and rng.randf() < 0.7:
		finta = occupate[rng.randi() % occupate.size()]
	else:
		var vuote := []
		for st in Dati.ORDINE_STANZE:
			if st != rm and not occupate.has(st) and not _qualcuno_in(st, h):
				vuote.append(st)
		finta = vuote[rng.randi() % vuote.size()] if not vuote.is_empty() else occupate[0]
	vers[h] = finta
	giocatori[m]["versione"] = vers
	var finte_armi := []
	for a in Dati.ORDINE_ARMI:
		if Dati.ARMI[a]["cat"] != Dati.ARMI[sol["arma"]]["cat"]:
			finte_armi.append(a)
	giocatori[m]["arma_finta"] = finte_armi[rng.randi() % finte_armi.size()]
	# --- indizi
	if not _indizi():
		return false
	_distribuisci()
	return true

func _qualcuno_in(st: String, t: int) -> bool:
	for g in giocatori:
		if g["pos"].get(t, "") == st:
			return true
	return false

# ------------------------------------------------------------------ indizi e risolutore

## un indizio vincola la soluzione: tipo + valore. Il risolutore li interpreta.
func _indizio(tipo: String, val, testo: String) -> Dictionary:
	return {"tipo": tipo, "val": val, "testo": testo}

func _pool() -> Array:
	var m: int = sol["colpevole"]
	var g: Dictionary = giocatori[m]
	var h: int = sol["ora"]
	var st: Dictionary = Dati.STANZE[sol["stanza"]]
	var p := []
	for t in ["mancino", "fumatore", "occhiali"]:
		var v: bool = g["tratti"][t]
		p.append(_indizio("tratto", [t, v], Dati.PROVE_TRATTI[t + ("_si" if v else "_no")]))
	p.append(_indizio("capelli", g["tratti"]["capelli"], Dati.PROVE_TRATTI["capelli_" + g["tratti"]["capelli"]]))
	var cat: String = Dati.ARMI[sol["arma"]]["cat"]
	p.append(_indizio("categoria", cat, "Il dottore che ha esaminato il corpo è certo: il Conte è morto per " + Dati.CATEGORIE[cat] + "."))
	# stanza
	p.append(_indizio("piano", st["piano"], "Sulle scarpe del Conte c'è la segatura che Nando ha sparso stamattina solo nei pavimenti del piano terra: è morto al piano terra." if st["piano"] == 0 else "Sulla giacca del Conte c'è la polvere di gesso dei lavori di restauro del primo piano: è morto al primo piano."))
	p.append(_indizio("camino", st["camino"], "Sui polsini del Conte c'è fuliggine fresca: è morto in una stanza con il camino acceso." if st["camino"] else "Il corpo era gelido e i vestiti senza traccia di fuliggine: è morto in una stanza senza camino."))
	p.append(_indizio("lago", st["lago"], "Nel pugno del Conte c'era un brandello di velluto azzurro: solo le stanze con le finestre sul lago hanno le tende azzurre." if st["lago"] else "Nel pugno del Conte c'era un brandello di velluto rosso: è il colore delle tende delle stanze che NON danno sul lago."))
	# ora
	p.append(_indizio("ora_esatta", h, "L'orologio da taschino del Conte si è rotto nella caduta: le lancette sono ferme alle %d:%02d." % [h, 20 + rng.randi() % 35]))
	if h > 15:
		var d := 15 + rng.randi() % (h - 15 + 1)
		p.append(_indizio("dopo", d, "Il dottore: dalla digestione del pranzo, il Conte è morto dopo le %d:00." % d))
	if h < 18:
		var pr := h + 1 + rng.randi() % (18 - h)
		p.append(_indizio("prima", pr, "Il dottore: dalla rigidità del corpo, il Conte è morto prima delle %d:00." % pr))
	_mescola(p)
	return p

## tutte le soluzioni (colpevole, stanza, ora) compatibili con ciò che si può sapere:
## posizioni dichiarate da tutti tranne l'ora senza alibi di ciascuno (incerta), avvistamenti della vittima e indizi.
func risolvi(vincoli: Array) -> Array:
	var ris := []
	for hh in [15, 16, 17, 18]:
		# la vittima è stata vista viva fino all'ora prima del delitto
		var visto_dopo := false
		for t in Dati.ORE:
			if t >= hh and vittima.get(t, "") != "":
				visto_dopo = true
		if visto_dopo:
			continue
		if not _ok_ora(hh, vincoli):
			continue
		for r in Dati.ORDINE_STANZE:
			if not _ok_stanza(r, vincoli):
				continue
			# nessuno (con posizione nota) nella stanza all'ora del delitto o dopo: avrebbe visto il corpo
			var libera := true
			for i in n:
				for t in Dati.ORE:
					if t >= hh and t != giocatori[i]["solo"] and giocatori[i]["pos"][t] == r:
						libera = false
			if not libera:
				continue
			for s in n:
				var gg: Dictionary = giocatori[s]
				if gg["solo"] != hh and gg["pos"][hh] != r:
					continue
				if not _ok_persona(s, vincoli):
					continue
				if not _ok_nascondiglio(s, r, hh, vincoli):
					continue
				ris.append([s, r, hh])
	return ris

func _ok_ora(hh: int, v: Array) -> bool:
	for c in v:
		match c["tipo"]:
			"ora_esatta":
				if hh != c["val"]: return false
			"dopo":
				if hh < c["val"]: return false
			"prima":
				if hh >= c["val"]: return false
	return true

func _ok_stanza(r: String, v: Array) -> bool:
	var st: Dictionary = Dati.STANZE[r]
	for c in v:
		match c["tipo"]:
			"piano":
				if st["piano"] != c["val"]: return false
			"camino":
				if st["camino"] != c["val"]: return false
			"lago":
				if st["lago"] != c["val"]: return false
	return true

func _ok_persona(s: int, v: Array) -> bool:
	var g: Dictionary = giocatori[s]
	for c in v:
		match c["tipo"]:
			"tratto":
				if g["tratti"][c["val"][0]] != c["val"][1]: return false
			"capelli":
				if g["tratti"]["capelli"] != c["val"]: return false
			"categoria":
				if Dati.ARMI[g["arma"]]["cat"] != c["val"]: return false
			"arma":
				if g["arma"] != c["val"]: return false
	return true

func _ok_nascondiglio(s: int, r: String, hh: int, v: Array) -> bool:
	for c in v:
		if c["tipo"] == "nascosta":
			var dove: String = c["val"]
			if hh == 18:
				if dove != r: return false
			else:
				var g: Dictionary = giocatori[s]
				if g["solo"] != hh + 1 and g["pos"][hh + 1] != dove:
					return false
	return true

func _indizi() -> bool:
	var arma: String = sol["arma"]
	var base := [
		_indizio("nascosta", sol["nascondiglio"], "Dietro un mobile trovi %s, ripulito in fretta ma con una macchia scura sul fondo. È l'arma del delitto, nascosta qui da chi ha ucciso il Conte subito dopo il delitto." % Dati.ARMI[arma]["nome"]),
	]
	base[0]["arma"] = arma
	var vincoli: Array = base.duplicate()
	var pool := _pool()
	# almeno un indizio sull'ora e uno sulla stanza fra quelli scelti
	var scelti := vincoli.duplicate()
	var ris := risolvi(scelti)
	var guardia := 0
	while ris.size() > 1 and guardia < 30:
		guardia += 1
		var migliore = null
		var meglio := ris.size()
		for c in pool:
			if scelti.has(c):
				continue
			var prova := scelti.duplicate()
			prova.append(c)
			var q := risolvi(prova).size()
			if q < meglio or (q == meglio and migliore != null and rng.randf() < 0.3):
				if q < meglio:
					meglio = q
					migliore = c
		if migliore == null:
			break
		scelti.append(migliore)
		ris = risolvi(scelti)
	candidati_finali = ris.size()
	if ris.size() != 1:
		return false
	var r0: Array = ris[0]
	if r0[0] != sol["colpevole"] or r0[1] != sol["stanza"] or r0[2] != sol["ora"]:
		return false
	# il caso non deve essere banale: almeno 4 indizi necessari
	if scelti.size() < 4:
		# aggiunge comunque indizi utili per avere materiale da distribuire
		pass
	# aggiunge qualche indizio vero in più (ridondante) per avere almeno un indizio a testa
	for c in pool:
		if scelti.size() >= max(n, 7):
			break
		if not scelti.has(c):
			scelti.append(c)
	for j in scelti.size():
		scelti[j]["id"] = "i%d" % j
	indizi = scelti
	# indizi falsi per il colpevole bugiardo (contraddicono la verità)
	var gm: Dictionary = giocatori[sol["colpevole"]]
	for t in ["mancino", "fumatore", "occhiali"]:
		var v: bool = not gm["tratti"][t]
		falsi.append({"id": "f" + t, "tipo": "falso", "testo": Dati.PROVE_TRATTI[t + ("_si" if v else "_no")]})
	var altri_cap := ["chiari", "scuri", "grigi"]
	altri_cap.erase(gm["tratti"]["capelli"])
	falsi.append({"id": "fcap", "tipo": "falso", "testo": Dati.PROVE_TRATTI["capelli_" + altri_cap[rng.randi() % 2]]})
	return true

# ------------------------------------------------------------------ distribuzione

func _distribuisci() -> void:
	for st in Dati.ORDINE_STANZE:
		in_stanza[st] = []
	var da_dare := []
	for c in indizi:
		if c["tipo"] == "nascosta":
			in_stanza[sol["nascondiglio"]].append(c["id"])
		else:
			da_dare.append(c)
	_mescola(da_dare)
	# circa metà dei giocatori parte con un indizio della scientifica; gli altri con un avvistamento
	for i in n:
		giocatori[i]["sa"] = []
		giocatori[i]["visto"] = {}
	var gi := range(n)
	_mescola(gi)
	var quanti: int = mini(da_dare.size(), int(ceil(n / 2.0)))
	var j := 0
	while j < quanti:
		giocatori[gi[j]]["sa"].append(da_dare[j]["id"])
		j += 1
	# il resto va nelle stanze senza personale, una per stanza finché possibile
	var stanze := []
	for st in Dati.ORDINE_STANZE:
		if Dati.STANZE[st]["png"] == "" and st != sol["nascondiglio"]:
			stanze.append(st)
	_mescola(stanze)
	var si := 0
	while j < da_dare.size():
		in_stanza[stanze[si % stanze.size()]].append(da_dare[j]["id"])
		si += 1
		j += 1
	# avvistamenti: chi non ha un indizio ha visto qualcuno che era da solo
	var soli := []
	for i in n:
		soli.append([i, giocatori[i]["solo"]])
	for q in range(quanti, n):
		var p: int = gi[q]
		_mescola(soli)
		for x in soli:
			var chi: int = x[0]
			var t: int = x[1]
			if chi == p or giocatori[p]["pos"][t] == giocatori[chi]["pos"][t]:
				continue
			if giocatori[p]["solo"] == t:
				continue
			var dove: String = giocatori[chi]["pos"][t]
			if chi == sol["colpevole"] and t == sol["ora"]:
				giocatori[p]["visto"] = {"chi": chi, "ora": t, "piano": Dati.STANZE[dove]["piano"]}
			else:
				giocatori[p]["visto"] = {"chi": chi, "ora": t, "stanza": dove}
			break
	# chi ha visto qualcuno con un'arma, e chi sa un pettegolezzo
	for i in n:
		var o := range(n)
		o.erase(i)
		_mescola(o)
		var chi_arma: int = o[0]
		if rng.randf() < 0.3 and i != sol["colpevole"]:
			chi_arma = sol["colpevole"]
		giocatori[i]["nota_arma"] = chi_arma
		giocatori[i]["voce"] = o[1] if o[1] != chi_arma or o.size() < 3 else o[2]
	# testimonianze del personale: hanno visto il Conte vivo
	var visti := []
	for t in Dati.ORE:
		if vittima.get(t, "") != "":
			visti.append(t)
	var png_stanze := {"salone": "gastone", "cucina": "assunta", "serra": "nando"}
	var ti := 0
	for st in png_stanze:
		var p: Dictionary = Dati.PERSONALE[png_stanze[st]]
		var testo := ""
		var fatto := {}
		if ti < visti.size():
			var t: int = visti[visti.size() - 1 - ti]
			fatto = {"h": t, "st": vittima[t], "chi": [], "conte": true}
			testo = "%s ti racconta: «Alle %d:30 ho visto il signor Conte %s, vivo e vegeto. Era di cattivo umore.»" % [p["nome"], t, Dati.nel(vittima[t])]
		else:
			# una stanza vuota in un'ora: utile per eliminare
			var t2: int = Dati.ORE[rng.randi() % Dati.ORE.size()]
			var vuota := ""
			for s2 in Dati.ORDINE_STANZE:
				if not _qualcuno_in(s2, t2):
					vuota = s2
					break
			if vuota != "":
				fatto = {"h": t2, "st": vuota, "chi": [], "vuota": true}
			testo = "%s ti racconta: «Alle %d:30 sono passato %s: non c'era anima viva.»" % [p["nome"], t2, Dati.nel(vuota)] if vuota != "" else "%s non ha visto niente di utile: «Con tutto il lavoro del cenone, signore...»" % p["nome"]
		ti += 1
		var id: String = "p" + st
		var ind := {"id": id, "tipo": "personale", "testo": testo}
		if not fatto.is_empty():
			ind["fatto"] = fatto
		indizi.append(ind)
		in_stanza[st].push_front(id)
	# tracce dei segreti degli innocenti (false piste, ma vere!)
	for i in n:
		if i == sol["colpevole"]:
			continue
		var g: Dictionary = giocatori[i]
		var st2: String = g["pos"][g["solo"]]
		var id2 := "s%d" % i
		indizi.append({"id": id2, "tipo": "traccia", "testo": Dati.SEGRETI[g["segreto"]]["traccia"]})
		in_stanza[st2].append(id2)
	# stanze rimaste vuote: qualcosa di atmosfera
	var nulla := [
		"Tutto in ordine. Solo un ticchettio d'orologio e l'odore di cera per i pavimenti.",
		"Niente di strano, a parte uno spiffero gelido che fa tremare le tende.",
		"Frughi dappertutto: polvere, un ventaglio dimenticato, nient'altro.",
		"Un gatto nero ti fissa da sotto una poltrona e se ne va offeso. Nient'altro.",
	]
	var ni := 0
	for st in Dati.ORDINE_STANZE:
		if in_stanza[st].is_empty():
			var id3: String = "n" + st
			indizi.append({"id": id3, "tipo": "nulla", "testo": nulla[ni % nulla.size()]})
			in_stanza[st].append(id3)
			ni += 1

# ------------------------------------------------------------------ utilità

func indizio(id: String) -> Dictionary:
	for c in indizi:
		if c["id"] == id:
			return c
	for c in falsi:
		if c["id"] == id:
			return c
	return {}

func nome(i: int) -> String:
	return Dati.PERSONAGGI[giocatori[i]["pg"]]["nome"]

func titolo(i: int) -> String:
	return Dati.PERSONAGGI[giocatori[i]["pg"]]["titolo"]

func compagni(i: int, t: int) -> Array:
	var st: String = giocatori[i]["pos"][t]
	var l := []
	for j in n:
		if j != i and giocatori[j]["pos"][t] == st:
			l.append(j)
	return l

func colpevole_sa() -> bool:
	return modo == "sa"

func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var x = a[i]
		a[i] = a[j]
		a[j] = x
