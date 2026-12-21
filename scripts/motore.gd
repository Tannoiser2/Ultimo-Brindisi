class_name Motore
extends RefCounted
## La serata: portate, azioni dal telefono (perquisire, interrogare), domande e risposte, accusa e punteggi.
## La TV è l'unica autorità: riceve gli atti dei telefoni e scrive lo stato (pubblico + segreti velati).

signal cronaca(testo: String)        # riga per il diario della TV
signal mossa(i: int, stanza: String)  # una pedina si sposta

const ATTESA_RISPOSTA := 75.0   # secondi, poi risponde il telefono da solo

var caso: Caso
var fase := "attesa"     # attesa, storia, indagine, accusa, fine
var portata := 0
var azioni_per_portata := 3
var g: Array = []        # stato vivo dei giocatori
var domande: Array = []  # domande in attesa di risposta
var prossimo_id := 1
var cronache: Array = []
var esito := {}

func nuovo(nomi: Array, modo: String, seme: int, azioni: int) -> bool:
	caso = Caso.new()
	if modo == "sorpresa":
		modo = "sa" if (seme % 2) == 0 else "nessuno"
	if not caso.genera(nomi.size(), modo, seme):
		return false
	azioni_per_portata = azioni
	g.clear()
	domande.clear()
	cronache.clear()
	esito = {}
	for i in nomi.size():
		g.append({
			"nome": str(nomi[i]), "azioni": 0, "stanza": "salone", "trovati": {}, "sa": caso.giocatori[i]["sa"].duplicate(),
			"registro": [], "accusa": {}, "letto": false,
		})
	fase = "storia"
	portata = 0
	_cronaca("Il conte Ottavio Valdarno è stato assassinato. Leggete la vostra storia sul telefono.")
	return true

func n() -> int:
	return g.size()

func _cronaca(t: String) -> void:
	cronache.append(t)
	if cronache.size() > 40:
		cronache.pop_front()
	cronaca.emit(t)

# ------------------------------------------------------------------ portate

func avanza() -> void:
	match fase:
		"storia":
			fase = "indagine"
			portata = 1
			_nuova_portata()
		"indagine":
			if portata < 4:
				portata += 1
				_nuova_portata()
			else:
				_chiudi_domande()
				fase = "accusa"
				portata = 5
				_cronaca("Mezzanotte si avvicina: ognuno faccia la sua accusa dal telefono.")
		"accusa":
			concludi()

func _nuova_portata() -> void:
	_chiudi_domande()
	for x in g:
		x["azioni"] = azioni_per_portata
	_cronaca("Arriva il %s. Ognuno ha %d azioni." % [str(Dati.PORTATE[portata]["nome"]).to_lower(), azioni_per_portata])

func tutti_fermi() -> bool:
	for x in g:
		if x["azioni"] > 0:
			return false
	return domande.is_empty()

func accuse_fatte() -> int:
	var c := 0
	for x in g:
		if not x["accusa"].is_empty():
			c += 1
	return c

# ------------------------------------------------------------------ atti dai telefoni

func atto(i: int, k: String, v: String) -> void:
	if i < 0 or i >= n():
		return
	match k:
		"letto":
			g[i]["letto"] = true
		"cerca":
			cerca(i, v)
		"chiedi":
			var d = JSON.parse_string(v)
			if d is Dictionary:
				chiedi(i, int(d.get("a", -1)), str(d.get("q", "")), int(d.get("h", 0)))
		"rispondi":
			var d2 = JSON.parse_string(v)
			if d2 is Dictionary:
				rispondi(int(d2.get("id", 0)), int(d2.get("o", 0)), i)
		"accusa":
			var d3 = JSON.parse_string(v)
			if d3 is Dictionary and fase == "accusa":
				g[i]["accusa"] = {"c": int(d3.get("c", -1)), "a": str(d3.get("a", "")), "s": str(d3.get("s", "")), "o": int(d3.get("o", 0))}
				_cronaca("%s ha consegnato la sua accusa." % g[i]["nome"])

func cerca(i: int, st: String) -> void:
	if fase != "indagine" or g[i]["azioni"] <= 0 or not Dati.STANZE.has(st):
		return
	g[i]["azioni"] -= 1
	g[i]["stanza"] = st
	mossa.emit(i, st)
	var lista: Array = caso.in_stanza[st]
	var k: int = g[i]["trovati"].get(st, 0)
	var testo := ""
	var id := ""
	if k < lista.size():
		id = lista[k]
		testo = caso.indizio(id)["testo"]
		g[i]["trovati"][st] = k + 1
	else:
		testo = "Hai già frugato ovunque: qui non c'è altro da scoprire."
	if id != "" and not g[i]["sa"].has(id) and caso.indizio(id).get("tipo", "") != "nulla":
		g[i]["sa"].append(id)
	var voce := {"t": "cerca", "st": st, "testo": testo, "p": portata}
	if id != "" and caso.indizio(id).has("fatto"):
		voce["f"] = caso.indizio(id)["fatto"]
	_annota(i, voce)
	_cronaca("%s perquisisce %s." % [g[i]["nome"], Dati.nel(st)])

# --- domande

const DOMANDE := {
	"dove": "Dove eri alle %d:00?",
	"chi": "Chi c'era con te alle %d:00?",
	"vittima": "Quando hai visto il Conte per l'ultima volta?",
	"arma": "Quale arma potevi procurarti?",
	"indizio": "Dimmi qualcosa che sai sul delitto.",
	"voce": "Chi altro aveva un motivo per uccidere il Conte?",
}

func testo_domanda(q: String, h: int) -> String:
	var t: String = DOMANDE.get(q, "")
	return t % h if "%d" in t else t

func chiedi(da: int, a: int, q: String, h: int) -> void:
	if fase != "indagine" or g[da]["azioni"] <= 0 or a < 0 or a >= n() or a == da or not DOMANDE.has(q):
		return
	if q in ["dove", "chi"] and not Dati.ORE.has(h):
		return
	for d in domande:
		if d["a"] == a and d["da"] == da:
			return   # una domanda alla volta alla stessa persona
	g[da]["azioni"] -= 1
	var op := opzioni(a, q, h)
	var d := {"id": prossimo_id, "da": da, "a": a, "q": q, "h": h, "op": op, "t": 0.0}
	prossimo_id += 1
	domande.append(d)
	_cronaca("%s interroga %s." % [g[da]["nome"], g[a]["nome"]])

## Le risposte possibili. La prima è quella data in automatico se non si risponde.
## [testo, vero(bool)]: le bugie le vede solo chi può mentire.
func opzioni(a: int, q: String, h: int) -> Array:
	var cg: Dictionary = caso.giocatori[a]
	var colpevole: bool = a == caso.sol["colpevole"]
	var bugiardo: bool = colpevole and caso.modo == "sa"
	var solo: int = cg["solo"]
	var op := []
	match q:
		"dove":
			var vero := "Ero %s." % Dati.nel(cg["pos"][h])
			var fv := {"h": h, "st": cg["pos"][h], "chi": [a]}
			if h == solo and caso.modo == "nessuno":
				op.append(["Non ricordo niente di quell'ora: buio totale.", true, {}])
			elif bugiardo:
				var finta: String = cg["versione"][h]
				op.append(["Ero %s." % Dati.nel(finta), finta == cg["pos"][h], {"h": h, "st": finta, "chi": [a]}])
				if finta != cg["pos"][h]:
					op.append([vero, true, fv])
				for st in Dati.ORDINE_STANZE:
					if st != finta and st != cg["pos"][h]:
						op.append(["Ero %s." % Dati.nel(st), false, {"h": h, "st": st, "chi": [a]}])
			else:
				op.append([vero, true, fv])
				if h == solo:
					op.append(["Preferisco non dirlo.", true, {}])
		"chi":
			var vero2 := _con_chi(a, h)
			var comp: Array = [a] + caso.compagni(a, h)
			var vit2: bool = caso.vittima.get(h, "") != "" and cg["pos"][h] == caso.vittima[h]
			if h == solo and caso.modo == "nessuno":
				op.append(["Non ricordo niente di quell'ora: buio totale.", true, {}])
			elif bugiardo and h == caso.sol["ora"]:
				op.append(["Ero da %s, nessuno può confermarlo." % Dati.acc(_gen(a), "solo", "sola"), false, {"h": h, "chi": [a], "solo": true}])
				var finta2: String = cg["versione"][h]
				var con := []
				for j in n():
					if j != a and caso.giocatori[j]["pos"][h] == finta2 and caso.giocatori[j]["solo"] != h:
						con.append(j)
				if not con.is_empty():
					op.append(["Ero con " + _elenco(con) + ".", false, {"h": h, "chi": [a] + con}])
				op.append(["Ero con il Conte.", true, {"h": h, "chi": [a], "conte": true}])
			else:
				op.append([vero2, true, {"h": h, "chi": comp, "conte": vit2, "solo": comp.size() == 1 and not vit2}])
				if h == solo:
					op.append(["Preferisco non dirlo.", true, {}])
				if bugiardo:
					op.append(["Ero da %s." % Dati.acc(_gen(a), "solo", "sola"), false, {"h": h, "chi": [a], "solo": true}])
		"vittima":
			var ultimo := -1
			for t in Dati.ORE:
				if caso.vittima.get(t, "") != "" and caso.giocatori[a]["pos"][t] == caso.vittima[t]:
					ultimo = t
			var vero3 := "Non l'ho visto per tutto il pomeriggio." if ultimo < 0 else "Alle %d:00, %s." % [ultimo, Dati.nel(caso.vittima[ultimo])]
			var fv3 := {} if ultimo < 0 else {"h": ultimo, "st": caso.vittima[ultimo], "chi": [a], "conte": true}
			if bugiardo:
				op.append([vero3, false, fv3])
				var hs: int = caso.sol["ora"]
				op.append(["Alle %d:00, %s." % [hs, Dati.nel(caso.sol["stanza"])], true, {"h": hs, "st": caso.sol["stanza"], "chi": [a], "conte": true}])
				if ultimo >= 0:
					op.append(["Non l'ho visto per tutto il pomeriggio.", false, {}])
			else:
				op.append([vero3, true, fv3])
		"arma":
			var vero4 := "%s. %s" % [Dati.ARMI[cg["arma"]]["breve"], Dati.ACCESSO[cg["arma"]]]
			if bugiardo:
				var f: String = cg["arma_finta"]
				op.append(["%s. %s" % [Dati.ARMI[f]["breve"], Dati.ACCESSO[f]], false])
				op.append([vero4, true])
			else:
				op.append([vero4, true])
		"indizio":
			var noti := []
			for id in g[a]["sa"]:
				var c := caso.indizio(id)
				if not c.is_empty() and c["tipo"] != "nulla":
					noti.append(id)
			if bugiardo:
				for f2 in caso.falsi:
					op.append([f2["testo"], false])
			for id2 in noti:
				op.append([caso.indizio(id2)["testo"], true])
			if not bugiardo and noti.is_empty():
				op.append(["Per ora non so niente di utile.", true])
		"voce":
			var v: int = cg["voce"]
			var mv: String = caso.giocatori[v]["movente"]
			op.append(["Ho sentito dire che %s %s." % [caso.nome(v), Dati.MOVENTI[mv]["voce"]], true])
			if bugiardo:
				for j2 in n():
					if j2 != a and j2 != v:
						op.append(["Ho sentito dire che %s %s." % [caso.nome(j2), Dati.MOVENTI[caso.giocatori[j2]["movente"]]["voce"]], true])
						break
			if bugiardo:
				op.append(["Non so niente di simili pettegolezzi.", false])
	return op

func _con_chi(a: int, h: int) -> String:
	var l := caso.compagni(a, h)
	var vit: bool = caso.vittima.get(h, "") != "" and caso.giocatori[a]["pos"][h] == caso.vittima[h]
	if l.is_empty() and not vit:
		return "Ero da %s." % Dati.acc(_gen(a), "solo", "sola")
	var nomi := []
	for j in l:
		nomi.append(caso.nome(j))
	if vit:
		nomi.append("il Conte")
	return "Ero con " + _elenco_nomi(nomi) + "."

func _gen(i: int) -> String:
	return Dati.PERSONAGGI[caso.giocatori[i]["pg"]]["g"]

func _elenco(l: Array) -> String:
	var nomi := []
	for j in l:
		nomi.append(caso.nome(j))
	return _elenco_nomi(nomi)

static func _elenco_nomi(nomi: Array) -> String:
	if nomi.size() == 1:
		return nomi[0]
	var ultimo: String = nomi[-1]
	return ", ".join(nomi.slice(0, nomi.size() - 1)) + (" ed " if ultimo.begins_with("E") else " e ") + ultimo

func rispondi(id: int, o: int, chi: int) -> void:
	for d in domande:
		if d["id"] == id:
			if chi >= 0 and chi != d["a"]:
				return
			var op: Array = d["op"]
			o = clampi(o, 0, op.size() - 1)
			var ris: String = op[o][0]
			domande.erase(d)
			var voce := {"t": "risposta", "a": d["a"], "q": testo_domanda(d["q"], d["h"]), "testo": ris, "p": portata}
			if op[o].size() > 2 and not op[o][2].is_empty():
				voce["f"] = op[o][2]
			_annota(d["da"], voce)
			_annota(d["a"], {"t": "risposto", "a": d["da"], "q": testo_domanda(d["q"], d["h"]), "testo": ris, "p": portata})
			_cronaca("%s ha risposto a %s." % [g[d["a"]]["nome"], g[d["da"]]["nome"]])
			return

func _annota(i: int, voce: Dictionary) -> void:
	voce["n"] = g[i]["registro"].size() + 1
	g[i]["registro"].append(voce)

func passa_tempo(dt: float) -> void:
	for d in domande.duplicate():
		d["t"] += dt
		if d["t"] >= ATTESA_RISPOSTA:
			rispondi(d["id"], 0, -1)

func _chiudi_domande() -> void:
	for d in domande.duplicate():
		rispondi(d["id"], 0, -1)

# ------------------------------------------------------------------ fine

func concludi() -> void:
	_chiudi_domande()
	fase = "fine"
	var s: Dictionary = caso.sol
	var m: int = s["colpevole"]
	var punti := []
	var sbagliati := 0
	var giusti := 0
	for i in n():
		var a: Dictionary = g[i]["accusa"]
		var p := 0
		var det := {"c": false, "a": false, "s": false, "o": false}
		if not a.is_empty():
			det["c"] = a["c"] == m
			det["a"] = a["a"] == s["arma"]
			det["s"] = a["s"] == s["stanza"]
			det["o"] = a["o"] == s["ora"]
			p = (3 if det["c"] else 0) + (1 if det["a"] else 0) + (1 if det["s"] else 0) + (1 if det["o"] else 0)
		if i != m:
			if det["c"]:
				giusti += 1
			else:
				sbagliati += 1
		punti.append({"i": i, "p": p, "det": det})
	var vince_colpevole := caso.modo == "sa" and giusti * 2 <= (n() - 1)
	if caso.modo == "sa":
		punti[m]["p"] = int(round(6.0 * sbagliati / maxf(n() - 1, 1)))
	var classifica := punti.duplicate()
	classifica.sort_custom(func(x, y): return x["p"] > y["p"])
	esito = {"punti": punti, "classifica": classifica, "vince_colpevole": vince_colpevole, "giusti": giusti}
	_cronaca("Mezzanotte! I Carabinieri sono arrivati. Ecco la verità.")

func racconto_finale() -> String:
	var s: Dictionary = caso.sol
	var m: int = s["colpevole"]
	return "Alle %d:00, %s, %s ha ucciso il conte Valdarno con %s. Il movente: %s. Poi ha nascosto l'arma %s." % [
		s["ora"], Dati.nel(s["stanza"]), caso.nome(m), Dati.ARMI[s["arma"]]["nome"],
		str(Dati.MOVENTI[caso.giocatori[m]["movente"]]["breve"]).to_lower(), Dati.nel(s["nascondiglio"])]

# ------------------------------------------------------------------ schede per i telefoni

func intro() -> String:
	var t := "Villa Ombrosa, sul lago di Como, %s. Il conte Ottavio Valdarno ha riunito parenti, amici e nemici per il cenone di San Silvestro: a mezzanotte, al brindisi, avrebbe fatto «un annuncio che cambierà la vita di tutti».\n\nAlle 19 il Conte non scende per l'aperitivo. Lo cercano ovunque: alle 19:30 Gastone, il maggiordomo, lo trova nella darsena in fondo al giardino, morto, avvolto in un telo. Il dottore è certo: è stato ucciso nel pomeriggio, in una delle stanze della villa, e poi trascinato fuori col buio.\n\nLa neve ha bloccato la strada: i Carabinieri arriveranno solo a mezzanotte. Nessuno ha lasciato la villa. L'assassino è seduto a questa tavola.\n\nPrima del brindisi dovete scoprire CHI è stato, con quale ARMA, in quale STANZA e a che ORA." % Dati.DATA
	if caso.modo == "nessuno":
		t += "\n\nC'è un dettaglio inquietante: il punch al rum servito dopo pranzo era corretto con il laudano. Ognuno di voi ha un'ora di buio totale nel pomeriggio. Nessuno, nemmeno l'assassino, sa con certezza cosa è successo: tutti dicono la verità, ma nessuno ricorda tutto."
	else:
		t += "\n\nTutti devono dire la verità. Tutti tranne uno: l'assassino sa di esserlo, e mentirà."
	return t

func scheda(i: int) -> Dictionary:
	var cg: Dictionary = caso.giocatori[i]
	var p: Dictionary = Dati.PERSONAGGI[cg["pg"]]
	var gen: String = p["g"]
	var colpevole: bool = i == caso.sol["colpevole"]
	var sa := caso.modo == "sa"
	var sch := {}
	sch["pg"] = p["nome"]
	sch["titolo"] = p["titolo"]
	sch["colore"] = Dati.NOMI_COLORI[i % 12]
	sch["chi"] = "Sei %s, %s." % [p["nome"], p["ruolo"]]
	sch["tratti"] = tratti(i)
	sch["movente"] = Dati.MOVENTI[cg["movente"]]["testo"]
	sch["movente_t"] = Dati.MOVENTI[cg["movente"]]["breve"]
	sch["arma"] = Dati.ACCESSO[cg["arma"]]
	sch["arma_t"] = Dati.ARMI[cg["arma"]]["breve"]
	var solo: int = cg["solo"]
	var dove_solo: String = cg["pos"][solo]
	var occ := ""
	if colpevole and sa:
		occ = "Dalle %d alle %d eri %s, da %s con il Conte." % [solo, solo + 1, Dati.nel(dove_solo), Dati.acc(gen, "solo", "sola")]
	elif sa:
		occ = "Dalle %d alle %d eri %s, da %s: nessuno può confermarlo. Il motivo è imbarazzante: %s. Su quell'ora puoi rifiutarti di rispondere." % [solo, solo + 1, Dati.nel(dove_solo), Dati.acc(gen, "solo", "sola"), Dati.SEGRETI[cg["segreto"]]["testo"]]
	else:
		occ = "Dalle %d alle %d è buio totale: il punch ti ha stordito e non ricordi niente. Nessuno può darti un alibi per quell'ora." % [solo, solo + 1]
	sch["occasione"] = occ
	if colpevole and sa:
		var s: Dictionary = caso.sol
		var dopo := "Subito dopo hai nascosto l'arma %s." % Dati.nel(s["nascondiglio"]) if s["ora"] < 18 else "Hai nascosto l'arma lì stesso, dietro un mobile."
		sch["segreto"] = "SEI TU L'ASSASSINO. Alle %d:%02d, %s, hai ucciso il Conte con %s. %s Col buio hai trascinato il corpo fino alla darsena. Se te lo chiedono, la tua versione è che alle %d:00 eri %s. Puoi mentire su tutto: gli altri devono dire la verità. Vinci se a mezzanotte non ti accusa più della metà degli altri." % [
			s["ora"], 10 + (s["ora"] * 7) % 40, Dati.nel(s["stanza"]), Dati.ARMI[s["arma"]]["nome"], dopo, s["ora"], Dati.nel(cg["versione"][s["ora"]])]
	else:
		sch["segreto"] = ""
	# il pomeriggio
	var ore := []
	for t in Dati.ORE:
		var st: String = cg["pos"][t]
		var riga := {"h": t, "st": st, "nome": Dati.nome_stanza(st)}
		if t == solo and not sa:
			riga["st"] = ""
			riga["nome"] = "?"
			var poi := "Ti sei ripreso alle %d:00 %s." % [t + 1, Dati.nel(cg["pos"][t + 1])] if t < 18 else "Ti sei ripreso all'ora dell'aperitivo, in salone."
			riga["testo"] = "Buio totale. " + poi
		elif t == solo:
			if colpevole:
				riga["testo"] = "Da %s con il Conte. Lo hai ucciso. (Versione da raccontare: ero %s.)" % [Dati.acc(gen, "solo", "sola"), Dati.nel(cg["versione"][t])]
			else:
				riga["testo"] = "Da %s: %s." % [Dati.acc(gen, "solo", "sola"), Dati.SEGRETI[cg["segreto"]]["testo"]]
		else:
			var att: Array = Caso.ATTIVITA[st]
			var testo := "Eri %s %s, %s." % [Dati.nel(st), att[(t + i) % att.size()], _con_chi(i, t).trim_suffix(".").trim_prefix("Ero ")]
			if caso.vittima.get(t, "") == st:
				testo += " Il Conte era nervoso e guardava spesso l'orologio."
			if colpevole and sa and t == caso.sol["ora"] + 1:
				testo += " Di nascosto hai infilato l'arma dietro un mobile."
			riga["testo"] = testo
		ore.append(riga)
	sch["ore"] = ore
	# cosa sai
	var noti := []
	for id in cg["sa"]:
		noti.append(caso.indizio(id)["testo"])
	var vis: Dictionary = cg.get("visto", {})
	if not vis.is_empty():
		var chi: int = vis["chi"]
		if vis.has("stanza"):
			noti.append("Alle %d:00 hai visto %s entrare %s, da %s." % [vis["ora"], caso.nome(chi), Dati.nel(vis["stanza"]), Dati.acc(Dati.PERSONAGGI[caso.giocatori[chi]["pg"]]["g"], "solo", "sola")])
		else:
			noti.append("Poco dopo le %d:00 hai visto %s %s, con aria furtiva." % [vis["ora"], caso.nome(chi), "salire le scale verso il primo piano" if vis["piano"] == 1 else "attraversare in fretta l'atrio del piano terra"])
	var na: int = cg["nota_arma"]
	noti.append("Oggi hai notato che %s sapeva come procurarsi %s." % [caso.nome(na), Dati.ARMI[caso.giocatori[na]["arma"]]["nome"]])
	var vo: int = cg["voce"]
	noti.append("Si mormora che %s %s." % [caso.nome(vo), Dati.MOVENTI[caso.giocatori[vo]["movente"]]["voce"]])
	sch["sai"] = noti
	return sch

func tratti(i: int) -> String:
	var t: Dictionary = caso.giocatori[i]["tratti"]
	var l := []
	for k in ["mancino", "fumatore", "occhiali"]:
		l.append(Dati.TRATTI[k]["nome_si"] if t[k] else Dati.TRATTI[k]["nome_no"])
	l.append("Capelli " + str(t["capelli"]))
	return " · ".join(l)

## ciò che il giocatore sa dall'inizio su chi era dove (per la piantina del telefono)
func fatti_iniziali(i: int) -> Array:
	var cg: Dictionary = caso.giocatori[i]
	var l := []
	for t in Dati.ORE:
		if t == cg["solo"] and caso.modo == "nessuno":
			continue
		var st: String = cg["pos"][t]
		l.append({"h": t, "st": st, "chi": [i] + caso.compagni(i, t), "conte": caso.vittima.get(t, "") == st or (t == caso.sol["ora"] and i == caso.sol["colpevole"]), "f": "tu"})
	var vis: Dictionary = cg.get("visto", {})
	if vis.has("stanza"):
		l.append({"h": vis["ora"], "st": vis["stanza"], "chi": [vis["chi"]], "f": "visto"})
	for id in cg["sa"]:
		var c := caso.indizio(id)
		if c.has("fatto"):
			var f: Dictionary = c["fatto"].duplicate()
			f["f"] = "personale"
			l.append(f)
	return l

## stato pubblico per tutti i telefoni
func pubblico() -> Dictionary:
	var gs := []
	for i in n():
		var cg: Dictionary = caso.giocatori[i]
		gs.append({"nome": g[i]["nome"], "pg": caso.nome(i), "titolo": caso.titolo(i), "tratti": tratti(i), "az": g[i]["azioni"], "st": g[i]["stanza"], "acc": not g[i]["accusa"].is_empty()})
	var d := {"fase": fase, "portata": portata, "nome_portata": Dati.PORTATE[portata]["nome"], "azioni": azioni_per_portata, "giocatori": gs, "modo": caso.modo, "intro": intro()}
	if fase == "fine":
		var s: Dictionary = caso.sol
		d["sol"] = {"c": s["colpevole"], "a": s["arma"], "s": s["stanza"], "o": s["ora"], "racconto": racconto_finale()}
		d["esito"] = esito
	return d

## parte segreta di un giocatore (la TV la vela con la sua chiave)
func segreto(i: int) -> Dictionary:
	var d := {"sch": scheda(i), "fatti": fatti_iniziali(i), "az": g[i]["azioni"], "st": g[i]["stanza"], "reg": g[i]["registro"].slice(-30), "trovati": g[i]["trovati"]}
	var mie := []
	for q in domande:
		if q["a"] == i:
			var op := []
			var bugiardo: bool = i == caso.sol["colpevole"] and caso.modo == "sa"
			for o in q["op"]:
				op.append({"t": o[0], "v": o[1] if bugiardo else true})
			mie.append({"id": q["id"], "da": q["da"], "q": testo_domanda(q["q"], q["h"]), "op": op, "resta": int(ATTESA_RISPOSTA - q["t"])})
	d["domande"] = mie
	var attese := []
	for q in domande:
		if q["da"] == i:
			attese.append({"a": q["a"], "q": testo_domanda(q["q"], q["h"])})
	d["attese"] = attese
	d["acc"] = g[i]["accusa"]
	return d

# ------------------------------------------------------------------ salvataggio (per riprendere se la TV si ricarica)

func salva() -> Dictionary:
	var nomi := []
	for x in g:
		nomi.append(x["nome"])
	return {"seme": caso.seme, "modo": caso.modo, "nomi": nomi, "azioni_pp": azioni_per_portata, "fase": fase, "portata": portata, "g": g, "esito": esito, "cronache": cronache, "prossimo": prossimo_id}

func carica(d: Dictionary) -> bool:
	if not nuovo(d.get("nomi", []), d.get("modo", "sa"), int(d.get("seme", 0)), int(d.get("azioni_pp", 3))):
		return false
	fase = d.get("fase", "storia")
	portata = int(d.get("portata", 0))
	g = d.get("g", g)
	esito = d.get("esito", {})
	cronache = d.get("cronache", [])
	prossimo_id = int(d.get("prossimo", 1))
	# i numeri tornano interi dopo il JSON
	for x in g:
		x["azioni"] = int(x["azioni"])
		var tr := {}
		for k in x["trovati"]:
			tr[k] = int(x["trovati"][k])
		x["trovati"] = tr
	return true
