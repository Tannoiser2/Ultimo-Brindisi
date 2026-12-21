extends Node
## La TV della cena con delitto: sala d'attesa con il QR code, la villa 3D con le pedine durante le portate,
## l'accusa a mezzanotte e il racconto finale continuo di tutto il pomeriggio.

const ORO := Color(0.86, 0.70, 0.36)
const CHAMPAGNE := Color(0.96, 0.90, 0.76)
const NERO := Color(0.05, 0.04, 0.04, 0.88)
const BORDEAUX := Color(0.42, 0.08, 0.12)

var rete: Rete
var villa: Villa
var motore: Motore
var ui: Control
var tema := Theme.new()
var f_titolo: Font
var f_testo: Font
var f_racconto: Font

var schermo := "sala"     # sala, gioco, finale
var posti := {}           # seat -> {uid, nome}
var ordine := []          # seat di ogni giocatore (indice = giocatore)
var bot := {}             # indice giocatore -> true per gli ospiti di prova
var modo := "sa"
var azioni := 3
var salvato := {}
var versione := 0
var da_pubblicare := false
var inviati := {}     # seat -> ultimo segreto mandato
var par := {}

# nodi
var pannello_sala: Control
var qr_rect: TextureRect
var lbl_codice: Label
var lbl_url: Label
var lista_sala: GridContainer
var btn_inizia: Button
var lbl_inizia: Label
var btn_modi := {}
var btn_azioni := {}
var btn_riprendi: Button

var hud: Control
var lbl_portata: Label
var lbl_ora: Label
var lbl_fase: Label
var btn_avanti: Button
var lista_gioc: VBoxContainer
var diario: Label
var riquadro: PanelContainer
var lbl_riquadro: Label

var finale: Control
var lbl_orologio: Label
var lbl_narra: Label
var pannello_esito: PanelContainer
var replay_attivo := false

func _ready() -> void:
	f_titolo = load("res://assets/font/Limelight-Regular.ttf")
	f_testo = load("res://assets/font/JosefinSans-Var.ttf")
	f_racconto = _peso(load("res://assets/font/CormorantGaramond-Var.ttf"), 600)
	f_testo = _peso(f_testo, 500)
	_tema()
	villa = Villa.new()
	add_child(villa)
	villa.giro_lento = true
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento)
	par = rete.parametri()
	var cl := CanvasLayer.new()
	add_child(cl)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = tema
	cl.add_child(ui)
	_crea_sala()
	_crea_hud()
	_crea_finale()
	_mostra("sala")
	if rete.web:
		rete.inizia()
	else:
		lbl_codice.text = "PROVA"
		lbl_url.text = "Fuori dal browser: aggiungi ospiti di prova"
	if par.has("azioni"):
		scegli_azioni(clampi(int(par["azioni"]), 2, 4))
	if par.has("modo"):
		scegli_modo(str(par["modo"]))
	if par.has("prova"):
		for i in int(par.get("prova", "8")):
			aggiungi_bot()

func _process(d: float) -> void:
	if motore and schermo == "gioco":
		var prima := motore.domande.size()
		motore.passa_tempo(d)
		if motore.domande.size() != prima:
			_cambiato()
		_bot_agiscono(d)
		if par.has("veloce"):
			_veloce(d)
	if da_pubblicare:
		da_pubblicare = false
		_pubblica()

# ------------------------------------------------------------------ tema grafico

func _peso(f: Font, w: int) -> Font:
	var fv := FontVariation.new()
	fv.base_font = f
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return fv

func _stile(fondo: Color, bordo: Color, raggio := 10, spessore := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = bordo
	s.set_border_width_all(spessore)
	s.set_corner_radius_all(raggio)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _tema() -> void:
	tema.default_font = f_testo
	tema.default_font_size = 26
	tema.set_color("font_color", "Label", CHAMPAGNE)
	tema.set_stylebox("normal", "Button", _stile(Color(0.10, 0.07, 0.06), ORO.darkened(0.25)))
	tema.set_stylebox("hover", "Button", _stile(Color(0.18, 0.12, 0.08), ORO))
	tema.set_stylebox("pressed", "Button", _stile(BORDEAUX, ORO))
	tema.set_stylebox("disabled", "Button", _stile(Color(0.08, 0.07, 0.07), Color(0.3, 0.27, 0.22)))
	tema.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	tema.set_color("font_color", "Button", CHAMPAGNE)
	tema.set_color("font_hover_color", "Button", Color.WHITE)
	tema.set_color("font_pressed_color", "Button", Color.WHITE)
	tema.set_color("font_disabled_color", "Button", Color(0.5, 0.46, 0.4))
	tema.set_stylebox("panel", "PanelContainer", _stile(NERO, ORO.darkened(0.3), 14, 2))

func _lbl(testo: String, dim := 26, font: Font = null, col := CHAMPAGNE) -> Label:
	var l := Label.new()
	l.text = testo
	l.add_theme_font_size_override("font_size", dim)
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", col)
	return l

func _btn(testo: String, dim := 26, cb := Callable()) -> Button:
	var b := Button.new()
	b.text = testo
	b.add_theme_font_size_override("font_size", dim)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

func _pannello(padre: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	padre.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	return v

func _mostra(s: String) -> void:
	schermo = s
	pannello_sala.visible = s == "sala"
	hud.visible = s == "gioco"
	finale.visible = s == "finale"

# ------------------------------------------------------------------ sala d'attesa

func _crea_sala() -> void:
	pannello_sala = Control.new()
	pannello_sala.set_anchors_preset(Control.PRESET_FULL_RECT)
	pannello_sala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(pannello_sala)
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.02, 0.03, 0.45)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pannello_sala.add_child(velo)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 50
	hb.offset_right = -50
	hb.offset_top = 40
	hb.offset_bottom = -40
	hb.add_theme_constant_override("separation", 40)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pannello_sala.add_child(hb)
	# sinistra: titolo e scelte
	var sx := _pannello(hb)
	sx.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sx.get_parent().size_flags_stretch_ratio = 1.25
	sx.add_child(_lbl(Dati.TITOLO, 96, f_titolo, ORO))
	sx.add_child(_lbl(Dati.SOTTOTITOLO + "  ·  " + Dati.DATA, 34, f_racconto, CHAMPAGNE))
	var intro := _lbl("Il conte Ottavio Valdarno è stato ucciso nel pomeriggio, nella sua villa sul lago di Como. Uno dei commensali è l'assassino. Ognuno riceve la sua storia sul telefono: movente, arma, occasione e cosa ha fatto ora per ora. A ogni portata ci si muove nella villa, si perquisiscono le stanze e si interrogano gli altri. A mezzanotte si accusa.", 25, f_testo, Color(0.88, 0.84, 0.74))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(700, 0)
	sx.add_child(intro)
	sx.add_child(_lbl("L'assassino", 30, f_titolo, ORO))
	var hm := HBoxContainer.new()
	hm.add_theme_constant_override("separation", 12)
	sx.add_child(hm)
	for k in [["sa", "Sa di esserlo e mente"], ["nessuno", "Nessuno lo sa"], ["sorpresa", "A sorpresa"]]:
		var b := _btn(k[1], 24, scegli_modo.bind(k[0]))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(200, 64)
		hm.add_child(b)
		btn_modi[k[0]] = b
	var spieg := _lbl("", 22, f_testo, Color(0.8, 0.76, 0.66))
	spieg.name = "SpiegaModo"
	spieg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spieg.custom_minimum_size = Vector2(700, 60)
	sx.add_child(spieg)
	sx.add_child(_lbl("Azioni per portata", 30, f_titolo, ORO))
	var ha := HBoxContainer.new()
	ha.add_theme_constant_override("separation", 12)
	sx.add_child(ha)
	for a in [2, 3, 4]:
		var b2 := _btn(str(a) + " azioni", 24, scegli_azioni.bind(a))
		b2.toggle_mode = true
		b2.custom_minimum_size = Vector2(170, 60)
		ha.add_child(b2)
		btn_azioni[a] = b2
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sx.add_child(sp)
	var hi := HBoxContainer.new()
	hi.add_theme_constant_override("separation", 16)
	sx.add_child(hi)
	btn_inizia = _btn("Si va a tavola", 40, inizia)
	btn_inizia.add_theme_font_override("font", f_titolo)
	btn_inizia.custom_minimum_size = Vector2(380, 86)
	hi.add_child(btn_inizia)
	lbl_inizia = _lbl("", 22)
	lbl_inizia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_inizia.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_inizia.custom_minimum_size = Vector2(250, 0)
	hi.add_child(lbl_inizia)
	var hp := HBoxContainer.new()
	hp.add_theme_constant_override("separation", 12)
	sx.add_child(hp)
	hp.add_child(_btn("Ospite di prova", 20, aggiungi_bot))
	hp.add_child(_btn("Schermo intero", 20, func(): rete.schermo_intero()))
	btn_riprendi = _btn("Riprendi la cena interrotta", 20, riprendi)
	btn_riprendi.visible = false
	hp.add_child(btn_riprendi)
	# destra: QR e invitati
	var dx := _pannello(hb)
	dx.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dx.alignment = BoxContainer.ALIGNMENT_BEGIN
	var tq := _lbl("Inquadra per sederti a tavola", 30, f_titolo, ORO)
	tq.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dx.add_child(tq)
	var cq := CenterContainer.new()
	dx.add_child(cq)
	var cornice := PanelContainer.new()
	cornice.add_theme_stylebox_override("panel", _stile(Color(0.97, 0.94, 0.86), ORO, 8, 4))
	cq.add_child(cornice)
	qr_rect = TextureRect.new()
	qr_rect.custom_minimum_size = Vector2(330, 330)
	qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	qr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cornice.add_child(qr_rect)
	lbl_codice = _lbl("...", 54, f_titolo, CHAMPAGNE)
	lbl_codice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dx.add_child(lbl_codice)
	lbl_url = _lbl("Collegamento in corso...", 18, f_testo, Color(0.75, 0.7, 0.6))
	lbl_url.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_url.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	lbl_url.custom_minimum_size = Vector2(500, 0)
	dx.add_child(lbl_url)
	dx.add_child(_lbl("Gli invitati", 30, f_titolo, ORO))
	lista_sala = GridContainer.new()
	lista_sala.columns = 2
	lista_sala.add_theme_constant_override("h_separation", 24)
	lista_sala.add_theme_constant_override("v_separation", 6)
	dx.add_child(lista_sala)
	scegli_modo("sa")
	scegli_azioni(3)

func scegli_modo(m: String) -> void:
	modo = m
	for k in btn_modi:
		btn_modi[k].button_pressed = k == m
	var l: Label = pannello_sala.find_child("SpiegaModo", true, false)
	if l:
		l.text = {
			"sa": "Un commensale sa di essere l'assassino e può mentire; gli innocenti dicono la verità (ma hanno un segreto su un'ora).",
			"nessuno": "Il punch era drogato: ognuno ha un'ora di buio. Tutti dicono la verità, nessuno sa chi è stato, nemmeno l'assassino.",
			"sorpresa": "Il gioco sceglie una delle due modalità e la rivela solo a tavola.",
		}[m]
	_aggiorna_sala()

func scegli_azioni(a: int) -> void:
	azioni = a
	for k in btn_azioni:
		btn_azioni[k].button_pressed = k == a
	_aggiorna_sala()

func _invitati() -> Array:
	var l := []
	var ks := posti.keys()
	ks.sort()
	for s in ks:
		l.append(s)
	return l

func _aggiorna_sala() -> void:
	if lista_sala == null:
		return
	for c in lista_sala.get_children():
		c.queue_free()
	var inv := _invitati()
	for j in inv.size():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var dot := ColorRect.new()
		dot.color = Dati.COLORI[j % 12]
		dot.custom_minimum_size = Vector2(22, 22)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var l := _lbl(posti[inv[j]]["nome"], 28)
		l.custom_minimum_size = Vector2(230, 0)
		l.clip_text = true
		h.add_child(l)
		lista_sala.add_child(h)
	var nn := inv.size()
	btn_inizia.disabled = nn < 4 or nn > 12
	if nn < 4:
		lbl_inizia.text = "Servono almeno 4 commensali (ora %d)." % nn
	elif nn > 12:
		lbl_inizia.text = "Al massimo 12 commensali."
	else:
		lbl_inizia.text = "%d commensali a tavola." % nn
	if schermo == "sala":
		_pubblica()

func _forse_parti() -> void:
	var con := int(par.get("parti_con", "0"))
	if con > 0 and posti.size() >= con and schermo == "sala":
		inizia.call_deferred()

func aggiungi_bot() -> void:
	if posti.size() >= 12:
		return
	var nomi := ["Zia Pina", "Nonno Gigi", "Cugino Ugo", "Rosa", "Teo", "Lalla", "Bepi", "Mimì", "Otto", "Nina", "Ciro", "Vale"]
	var s := 100
	while posti.has(s):
		s += 1
	posti[s] = {"uid": "bot", "nome": nomi[(s - 100) % nomi.size()]}
	_aggiorna_sala()
	_forse_parti()

func _qr(testo: String) -> void:
	var bits := rete.qr(testo)
	if bits == "":
		return
	var nq := int(round(sqrt(bits.length())))
	var bordo := 2
	var img := Image.create(nq + bordo * 2, nq + bordo * 2, false, Image.FORMAT_RGB8)
	img.fill(Color(0.97, 0.94, 0.86))
	for y in nq:
		for x in nq:
			if bits[y * nq + x] == "1":
				img.set_pixel(x + bordo, y + bordo, Color(0.08, 0.05, 0.04))
	qr_rect.texture = ImageTexture.create_from_image(img)

# ------------------------------------------------------------------ partita

func inizia() -> void:
	var inv := _invitati()
	if inv.size() < 4:
		return
	ordine = inv
	bot.clear()
	var nomi := []
	for j in inv.size():
		nomi.append(posti[inv[j]]["nome"])
		if posti[inv[j]]["uid"] == "bot":
			bot[j] = true
	motore = Motore.new()
	motore.cronaca.connect(_su_cronaca)
	motore.mossa.connect(func(i, st): villa.posiziona(i, st))
	var seme := int(Time.get_unix_time_from_system()) % 1000000 + randi() % 1000
	if not motore.nuovo(nomi, modo, seme, azioni):
		lbl_inizia.text = "Non riesco a preparare il delitto, riprova."
		return
	for j in bot:
		motore.g[j]["letto"] = true
	inviati.clear()
	rete.etichetta("*", "")
	_avvia_tavola()
	rete.suono("turno")
	_cambiato()

func _avvia_tavola() -> void:
	var nomi := []
	for x in motore.g:
		nomi.append(x["nome"])
	villa.giro_lento = false
	villa.crea_pedine(nomi)
	for i in motore.n():
		villa.posiziona(i, motore.g[i]["stanza"], false)
	villa.inquadra(Vector3(0, 0.5, -3.5), 30.0, 0.0, -55.0)
	_crea_righe()
	_mostra("gioco")
	_aggiorna_hud()

func avanti() -> void:
	if motore == null:
		return
	if motore.fase == "accusa":
		motore.concludi()
		_cambiato()
		avvia_finale()
		return
	motore.avanza()
	rete.suono("turno")
	_cambiato()

func riprendi() -> void:
	if salvato.is_empty():
		return
	var d: Dictionary = salvato
	posti = {}
	var ps: Dictionary = d.get("posti", {})
	for k in ps:
		posti[int(k)] = ps[k]
	ordine = []
	for s in d.get("ordine", []):
		ordine.append(int(s))
	modo = d.get("modo_scelto", "sa")
	motore = Motore.new()
	motore.cronaca.connect(_su_cronaca)
	motore.mossa.connect(func(i, st): villa.posiziona(i, st))
	if not motore.carica(d.get("motore", {})):
		return
	bot.clear()
	for j in ordine.size():
		if posti.has(ordine[j]) and posti[ordine[j]]["uid"] == "bot":
			bot[j] = true
	rete.avvia(str(d.get("codice", "")))
	inviati.clear()
	_avvia_tavola()
	if motore.fase == "fine":
		avvia_finale()
	_cambiato()

func nuova_partita() -> void:
	motore = null
	replay_attivo = false
	rete.salva_remoto("")
	villa.mostra_vittima("")
	villa.illumina_delitto("", false)
	villa.evidenzia("")
	villa.crea_pedine([])
	villa.giro_lento = true
	# i bot restano, i telefoni restano seduti
	_mostra("sala")
	_aggiorna_sala()

func _seat_di(i: int) -> int:
	return ordine[i] if i >= 0 and i < ordine.size() else -1

func _indice_di(seat: int) -> int:
	return ordine.find(seat)

func _cambiato() -> void:
	da_pubblicare = true
	_aggiorna_hud()

func _pubblica() -> void:
	versione += 1
	if motore == null or schermo == "sala":
		var l := []
		for s in _invitati():
			l.append(posti[s]["nome"])
		rete.stato({"v": versione, "fase": "sala", "g": l, "ok": l.size() >= 4})
		return
	var d := {"v": versione, "fase": motore.fase, "pub": motore.pubblico(), "orario": Dati.ORARI_CENA[motore.portata]}
	var sedi := {}
	for i in motore.n():
		var s := _seat_di(i)
		sedi[str(s)] = i
		if bot.has(i) or not posti.has(s):
			continue
		# il segreto va nel ramo labels/<posto>, solo quando cambia (lo stato «game» deve restare sotto i 20000 caratteri)
		var testo := JSON.stringify(motore.segreto(i))
		var chiave := str(posti[s]["uid"]) + ":" + rete.codice
		if inviati.get(s, "") != chiave + testo:
			inviati[s] = chiave + testo
			rete.etichetta(str(s), Dati.vela_gz(testo, chiave))
	d["sedi"] = sedi
	rete.stato(d)
	var sp := {}
	for k in posti:
		sp[str(k)] = posti[k]
	rete.salva_remoto(JSON.stringify({"codice": rete.codice, "posti": sp, "ordine": ordine, "modo_scelto": modo, "motore": motore.salva()}))

# ------------------------------------------------------------------ eventi di rete

func _evento(e: Dictionary) -> void:
	match str(e.get("e", "")):
		"pronto":
			var s := str(e.get("salvato", ""))
			if s != "":
				var d = JSON.parse_string(s)
				if d is Dictionary and d.has("motore"):
					salvato = d
					btn_riprendi.visible = true
			rete.avvia("")
		"stanza":
			lbl_codice.text = str(e.get("codice", ""))
			lbl_url.text = str(e.get("url", ""))
			_qr(str(e.get("url", "")))
			_pubblica()
		"posto":
			var s := int(e.get("s", -1))
			var uid := str(e.get("uid", ""))
			var nome := str(e.get("nome", "?")).strip_edges().substr(0, 14)
			if s < 0 or uid == "":
				return
			if schermo == "sala":
				posti[s] = {"uid": uid, "nome": nome if nome != "" else "Ospite"}
				rete.suono("tocca")
				_aggiorna_sala()
				_forse_parti()
			elif posti.has(s):
				# rientro dallo stesso posto (stesso telefono): aggiorna l'uid se il posto era suo
				posti[s]["uid"] = uid
				_cambiato()
		"via":
			var s2 := int(e.get("s", -1))
			if schermo == "sala":
				posti.erase(s2)
				_aggiorna_sala()
		"atto":
			_atto(int(e.get("s", -1)), str(e.get("k", "")), str(e.get("v", "")))
		"errore":
			lbl_url.text = "Problema di rete: " + str(e.get("msg", ""))

func _atto(seat: int, k: String, v: String) -> void:
	if motore == null or not posti.has(seat):
		return
	var i := _indice_di(seat)
	if i < 0:
		return
	var testo := Dati.svela(v, str(posti[seat]["uid"]) + ":" + rete.codice)
	motore.atto(i, k, testo)
	if k in ["chiedi", "rispondi"]:
		rete.suono("carta")
	_cambiato()

# ------------------------------------------------------------------ ospiti di prova

## solo per le prove (?veloce): la cena va avanti da sola quando tutti hanno finito
var _attesa_veloce := 0.0
func _veloce(d: float) -> void:
	_attesa_veloce += d
	if _attesa_veloce < 2.0:
		return
	var pronto := false
	match motore.fase:
		"storia":
			pronto = motore.g.all(func(x): return x["letto"])
		"indagine":
			pronto = motore.tutti_fermi()
		"accusa":
			pronto = motore.accuse_fatte() == motore.n()
	if pronto:
		_attesa_veloce = 0.0
		avanti()

var _attesa_bot := 0.0
func _bot_agiscono(d: float) -> void:
	if bot.is_empty():
		return
	_attesa_bot -= d
	if _attesa_bot > 0:
		return
	var veloce := par.has("veloce")
	_attesa_bot = 0.3 if veloce else 1.2
	var fatto := false
	for i in bot:
		for q in motore.domande:
			if q["a"] == i and q["t"] > 2.0:
				motore.rispondi(q["id"], 0, i)
				fatto = true
				break
		if fatto:
			break
		if motore.fase == "indagine" and motore.g[i]["azioni"] > 0 and (veloce or randf() < 0.35):
			if randf() < 0.6:
				motore.cerca(i, Dati.ORDINE_STANZE[randi() % 10])
			else:
				var a: int = (i + 1 + randi() % (motore.n() - 1)) % motore.n()
				motore.chiedi(i, a, ["dove", "chi", "vittima", "arma", "indizio", "voce"][randi() % 6], 14 + randi() % 5)
			fatto = true
			break
		if motore.fase == "accusa" and motore.g[i]["accusa"].is_empty():
			motore.atto(i, "accusa", JSON.stringify({"c": randi() % motore.n(), "a": Dati.ORDINE_ARMI[randi() % 11], "s": Dati.ORDINE_STANZE[randi() % 10], "o": 15 + randi() % 4}))
			fatto = true
			break
	if fatto:
		_cambiato()

# ------------------------------------------------------------------ HUD della tavola

func _crea_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	# barra in alto
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 12
	top.custom_minimum_size = Vector2(0, 96)
	hud.add_child(top)
	var ht := HBoxContainer.new()
	ht.add_theme_constant_override("separation", 26)
	top.add_child(ht)
	var vt := VBoxContainer.new()
	vt.add_theme_constant_override("separation", 0)
	ht.add_child(vt)
	lbl_portata = _lbl("Aperitivo", 46, f_titolo, ORO)
	vt.add_child(lbl_portata)
	lbl_fase = _lbl("", 22, f_testo, Color(0.86, 0.8, 0.68))
	lbl_fase.custom_minimum_size = Vector2(520, 0)
	vt.add_child(lbl_fase)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ht.add_child(sp)
	var vo := VBoxContainer.new()
	vo.add_theme_constant_override("separation", 0)
	ht.add_child(vo)
	var t1 := _lbl("Villa Ombrosa, ore", 18, f_testo, Color(0.75, 0.7, 0.6))
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vo.add_child(t1)
	lbl_ora = _lbl("20:00", 48, f_titolo, CHAMPAGNE)
	lbl_ora.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vo.add_child(lbl_ora)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ht.add_child(sp2)
	btn_avanti = _btn("Servite l'antipasto", 28, avanti)
	btn_avanti.add_theme_font_override("font", f_titolo)
	btn_avanti.custom_minimum_size = Vector2(380, 72)
	btn_avanti.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ht.add_child(btn_avanti)
	var bs := _btn("Schermo intero", 20, func(): rete.schermo_intero())
	bs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ht.add_child(bs)
	# commensali a destra
	var dx := PanelContainer.new()
	dx.anchor_left = 1.0
	dx.anchor_right = 1.0
	dx.anchor_top = 0.0
	dx.anchor_bottom = 1.0
	dx.offset_left = -440
	dx.offset_right = -16
	dx.offset_top = 124
	dx.offset_bottom = -190
	hud.add_child(dx)
	lista_gioc = VBoxContainer.new()
	lista_gioc.add_theme_constant_override("separation", 4)
	dx.add_child(lista_gioc)
	# diario in basso
	var bot_p := PanelContainer.new()
	bot_p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_p.offset_left = 16
	bot_p.offset_right = -16
	bot_p.offset_top = -176
	bot_p.offset_bottom = -12
	hud.add_child(bot_p)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	bot_p.add_child(hb)
	var tit := _lbl("Cronaca\ndella\nserata", 26, f_titolo, ORO)
	tit.custom_minimum_size = Vector2(150, 0)
	hb.add_child(tit)
	diario = _lbl("", 23, f_testo, CHAMPAGNE)
	diario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diario.custom_minimum_size = Vector2(600, 0)
	diario.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diario.max_lines_visible = 4
	hb.add_child(diario)
	# riquadro centrale per aperitivo e accusa
	riquadro = PanelContainer.new()
	riquadro.anchor_left = 0.5
	riquadro.anchor_right = 0.5
	riquadro.anchor_top = 0.5
	riquadro.anchor_bottom = 0.5
	riquadro.offset_left = -560
	riquadro.offset_right = 340
	riquadro.offset_top = -170
	riquadro.offset_bottom = 120
	riquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(riquadro)
	lbl_riquadro = _lbl("", 30, f_racconto, CHAMPAGNE)
	lbl_riquadro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_riquadro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_riquadro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_riquadro.custom_minimum_size = Vector2(860, 0)
	riquadro.add_child(lbl_riquadro)

var righe := []
func _crea_righe() -> void:
	for c in lista_gioc.get_children():
		c.queue_free()
	righe.clear()
	var nn := motore.n()
	var alt := clampi(int(700 / max(nn, 1)) - 4, 48, 74)
	for i in nn:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.custom_minimum_size = Vector2(400, alt)
		var dot := ColorRect.new()
		dot.color = Dati.COLORI[i % 12]
		dot.custom_minimum_size = Vector2(16, alt - 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.custom_minimum_size = Vector2(250, 0)
		h.add_child(v)
		var n1 := _lbl(motore.g[i]["nome"], 24 if nn <= 9 else 21, f_testo, CHAMPAGNE)
		n1.clip_text = true
		n1.custom_minimum_size = Vector2(250, 0)
		v.add_child(n1)
		var n2 := _lbl(motore.caso.nome(i), 18 if nn <= 9 else 16, f_racconto, Color(0.8, 0.74, 0.62))
		n2.clip_text = true
		n2.custom_minimum_size = Vector2(250, 0)
		v.add_child(n2)
		var st := _lbl("", 17, f_testo, Color(0.7, 0.66, 0.58))
		st.clip_text = true
		st.custom_minimum_size = Vector2(250, 0)
		v.add_child(st)
		var pall := HBoxContainer.new()
		pall.add_theme_constant_override("separation", 5)
		pall.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pall.custom_minimum_size = Vector2(96, 0)
		h.add_child(pall)
		for a in 4:
			var c := Panel.new()
			c.custom_minimum_size = Vector2(18, 18)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(9)
			sb.bg_color = ORO
			c.add_theme_stylebox_override("panel", sb)
			pall.add_child(c)
		lista_gioc.add_child(h)
		righe.append({"st": st, "pall": pall, "n1": n1})

func _aggiorna_hud() -> void:
	if motore == null or hud == null:
		return
	var p: Dictionary = Dati.PORTATE[motore.portata]
	lbl_portata.text = p["nome"]
	lbl_ora.text = Dati.ORARI_CENA[motore.portata]
	match motore.fase:
		"storia":
			var letti := 0
			for x in motore.g:
				if x["letto"]:
					letti += 1
			lbl_fase.text = "Leggete la vostra storia (%d su %d l'hanno letta)" % [letti, motore.n()]
			btn_avanti.text = "Servite l'antipasto"
			riquadro.visible = true
			var m := "L'assassino sa di esserlo e mentirà." if motore.caso.modo == "sa" else "Il punch era drogato: nessuno sa chi è stato, nemmeno l'assassino."
			lbl_riquadro.text = "Il conte Ottavio Valdarno è stato trovato morto nella darsena.\nÈ stato ucciso nel pomeriggio, in una stanza della villa.\n%s\n\nOgnuno legga in silenzio la sua storia sul telefono.\nQuando tutti sono pronti, si serve l'antipasto." % m
		"indagine":
			var resta := 0
			for x in motore.g:
				resta += int(x["azioni"])
			lbl_fase.text = "Perquisite le stanze e interrogate i commensali (azioni rimaste: %d)" % resta
			btn_avanti.text = "Servite il " + str(Dati.PORTATE[motore.portata + 1]["nome"]).to_lower() if motore.portata < 4 else "È quasi mezzanotte"
			riquadro.visible = false
		"accusa":
			lbl_fase.text = "Accuse consegnate: %d su %d" % [motore.accuse_fatte(), motore.n()]
			btn_avanti.text = "Svelate la verità"
			riquadro.visible = true
			lbl_riquadro.text = "Mancano cinque minuti a mezzanotte.\nOgnuno scelga dal telefono colpevole, arma, stanza e ora.\n\nAccuse consegnate: %d su %d" % [motore.accuse_fatte(), motore.n()]
		_:
			riquadro.visible = false
	for i in righe.size():
		if i >= motore.n():
			break
		var r: Dictionary = righe[i]
		var x: Dictionary = motore.g[i]
		var stato := Dati.nome_stanza(x["stanza"])
		if motore.fase == "storia":
			stato = "Ha letto la storia" if x["letto"] else "Sta leggendo..."
		elif motore.fase == "accusa" or motore.fase == "fine":
			stato = "Accusa consegnata" if not x["accusa"].is_empty() else "Sta decidendo..."
		else:
			for q in motore.domande:
				if q["a"] == i:
					stato = "Deve rispondere a " + motore.g[q["da"]]["nome"]
		r["st"].text = stato
		var pall: HBoxContainer = r["pall"]
		for a in pall.get_child_count():
			var c: Panel = pall.get_child(a)
			c.visible = a < motore.azioni_per_portata and motore.fase == "indagine"
			var sb: StyleBoxFlat = c.get_theme_stylebox("panel")
			sb.bg_color = ORO if a < int(x["azioni"]) else Color(0.25, 0.22, 0.2)
	var righe_d: Array = motore.cronache.slice(-4)
	diario.text = "\n".join(righe_d)

func _su_cronaca(_t: String) -> void:
	pass

# ------------------------------------------------------------------ finale: il racconto continuo

func _crea_finale() -> void:
	finale = Control.new()
	finale.set_anchors_preset(Control.PRESET_FULL_RECT)
	finale.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(finale)
	var top := PanelContainer.new()
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.offset_left = -330
	top.offset_right = 330
	top.offset_top = 14
	top.offset_bottom = 120
	finale.add_child(top)
	var vt := VBoxContainer.new()
	vt.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(vt)
	var t := _lbl("Il pomeriggio del delitto", 26, f_titolo, ORO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vt.add_child(t)
	lbl_orologio = _lbl("14:00", 52, f_titolo, CHAMPAGNE)
	lbl_orologio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vt.add_child(lbl_orologio)
	var bp := PanelContainer.new()
	bp.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bp.offset_left = 120
	bp.offset_right = -120
	bp.offset_top = -150
	bp.offset_bottom = -16
	finale.add_child(bp)
	lbl_narra = _lbl("", 32, f_racconto, CHAMPAGNE)
	lbl_narra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_narra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_narra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_narra.custom_minimum_size = Vector2(1200, 0)
	bp.add_child(lbl_narra)
	pannello_esito = PanelContainer.new()
	pannello_esito.anchor_left = 0.5
	pannello_esito.anchor_right = 0.5
	pannello_esito.anchor_top = 0.5
	pannello_esito.anchor_bottom = 0.5
	pannello_esito.offset_left = -820
	pannello_esito.offset_right = 820
	pannello_esito.offset_top = -400
	pannello_esito.offset_bottom = 400
	pannello_esito.visible = false
	pannello_esito.add_theme_stylebox_override("panel", _stile(Color(0.05, 0.04, 0.04, 0.96), ORO, 16, 3))
	finale.add_child(pannello_esito)

func avvia_finale() -> void:
	_mostra("finale")
	pannello_esito.visible = false
	lbl_narra.get_parent().visible = true
	lbl_orologio.get_parent().get_parent().visible = true
	replay_attivo = true
	villa.evidenzia("")
	villa.raddrizza_vittima()
	villa.mostra_vittima("")
	villa.illumina_delitto("", false)
	villa.inquadra(Vector3(0, 0.5, -3.5), 31.0, 0.0, -58.0)
	_racconto()

func _racconto() -> void:
	var c: Caso = motore.caso
	var s: Dictionary = c.sol
	var m: int = s["colpevole"]
	var tw := create_tween()
	tw.tween_interval(1.0)
	for t in Dati.ORE:
		tw.tween_callback(func():
			if not replay_attivo:
				return
			lbl_orologio.text = "%d:00" % t
			for i in c.n:
				villa.posiziona(i, c.giocatori[i]["pos"][t])
			if t < s["ora"]:
				villa.mostra_vittima(c.vittima[t] if c.vittima.get(t, "") != "" else s["stanza"])
				lbl_narra.text = _frase_ora(t)
			elif t == s["ora"]:
				villa.mostra_vittima(s["stanza"])
				villa.evidenzia(s["stanza"])
				lbl_narra.text = "Alle %d:00 %s resta da %s con il Conte, %s..." % [t, c.nome(m), Dati.acc(Dati.PERSONAGGI[c.giocatori[m]["pg"]]["g"], "solo", "sola"), Dati.nel(s["stanza"])]
				rete.suono("no")
			else:
				lbl_narra.text = _frase_ora(t))
		if t == s["ora"]:
			tw.tween_interval(2.2)
			tw.tween_callback(func():
				if not replay_attivo:
					return
				villa.vittima_a_terra()
				villa.illumina_delitto(s["stanza"], true)
				lbl_narra.text = "...e lo uccide con %s." % Dati.ARMI[s["arma"]]["nome"])
			tw.tween_interval(2.6)
		else:
			tw.tween_interval(3.2)
	tw.tween_callback(func():
		if not replay_attivo:
			return
		lbl_orologio.text = "19:30"
		villa.illumina_delitto("", false)
		villa.evidenzia("")
		lbl_narra.text = "Col buio, il corpo viene trascinato fino alla darsena. Ed è lì che Gastone lo trova, alle 19:30."
		var tv := create_tween()
		tv.tween_property(villa.vittima, "position", Vector3(4.5, 0.2, 12.0), 2.0).set_trans(Tween.TRANS_SINE))
	tw.tween_interval(3.4)
	tw.tween_callback(func():
		if replay_attivo:
			_mostra_esito())

func _frase_ora(t: int) -> String:
	var c: Caso = motore.caso
	var vit: String = c.vittima.get(t, "")
	if vit != "":
		var con := []
		for i in c.n:
			if c.giocatori[i]["pos"][t] == vit:
				con.append(c.nome(i))
		return "Alle %d:00 il Conte è %s con %s." % [t, Dati.nel(vit), Motore._elenco_nomi(con)]
	return "Alle %d:00 la villa è silenziosa. Il Conte non risponde più." % t

func _mostra_esito() -> void:
	for ch in pannello_esito.get_children():
		ch.queue_free()
	pannello_esito.visible = true
	lbl_narra.get_parent().visible = false
	lbl_orologio.get_parent().get_parent().visible = false
	var c: Caso = motore.caso
	var s: Dictionary = c.sol
	var m: int = s["colpevole"]
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 40)
	pannello_esito.add_child(hb)
	var sx := VBoxContainer.new()
	sx.add_theme_constant_override("separation", 12)
	sx.custom_minimum_size = Vector2(800, 0)
	hb.add_child(sx)
	sx.add_child(_lbl("La verità", 54, f_titolo, ORO))
	var chi := _lbl("%s (%s)" % [c.nome(m), motore.g[m]["nome"]], 40, f_titolo, CHAMPAGNE)
	sx.add_child(chi)
	for riga in [["Arma", Dati.ARMI[s["arma"]]["nome"]], ["Stanza", Dati.nome_stanza(s["stanza"])], ["Ora", "fra le %d e le %d" % [s["ora"], s["ora"] + 1]], ["Movente", Dati.MOVENTI[c.giocatori[m]["movente"]]["breve"]]]:
		var h := HBoxContainer.new()
		var a := _lbl(riga[0], 26, f_titolo, ORO)
		a.custom_minimum_size = Vector2(170, 0)
		h.add_child(a)
		var b := _lbl(riga[1], 28, f_testo, CHAMPAGNE)
		h.add_child(b)
		sx.add_child(h)
	var rac := _lbl(motore.racconto_finale(), 26, f_racconto, Color(0.9, 0.85, 0.74))
	rac.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rac.custom_minimum_size = Vector2(780, 0)
	sx.add_child(rac)
	var verdetto := ""
	if c.modo == "sa":
		verdetto = "L'assassino l'ha fatta franca!" if motore.esito.get("vince_colpevole", false) else "L'assassino è stato smascherato!"
	else:
		verdetto = "%d commensali su %d hanno indovinato il colpevole." % [int(motore.esito.get("giusti", 0)), motore.n() - 1]
	sx.add_child(_lbl(verdetto, 34, f_titolo, Color(1.0, 0.55, 0.45)))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sx.add_child(sp)
	var hbb := HBoxContainer.new()
	hbb.add_theme_constant_override("separation", 16)
	sx.add_child(hbb)
	hbb.add_child(_btn("Rivedi il pomeriggio", 24, avvia_finale))
	hbb.add_child(_btn("Nuova cena", 24, nuova_partita))
	var dx := VBoxContainer.new()
	dx.add_theme_constant_override("separation", 6)
	dx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(dx)
	dx.add_child(_lbl("Classifica", 40, f_titolo, ORO))
	var cl: Array = motore.esito.get("classifica", [])
	var dim := 26 if cl.size() <= 8 else 21
	for pos in cl.size():
		var e: Dictionary = cl[pos]
		var i: int = e["i"]
		var h2 := HBoxContainer.new()
		h2.add_theme_constant_override("separation", 10)
		var dot := ColorRect.new()
		dot.color = Dati.COLORI[i % 12]
		dot.custom_minimum_size = Vector2(16, 16)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h2.add_child(dot)
		var n1 := _lbl(motore.g[i]["nome"], dim, f_testo, CHAMPAGNE)
		n1.custom_minimum_size = Vector2(260, 0)
		n1.clip_text = true
		h2.add_child(n1)
		var det: Dictionary = e["det"]
		var segni := ""
		if i == m and c.modo == "sa":
			segni = "l'assassino"
		elif motore.g[i]["accusa"].is_empty():
			segni = "nessuna accusa"
		else:
			var l := []
			for kk in [["c", "colpevole"], ["a", "arma"], ["s", "stanza"], ["o", "ora"]]:
				if det[kk[0]]:
					l.append(kk[1])
			segni = ", ".join(l) if not l.is_empty() else "tutto sbagliato"
		var n2 := _lbl(segni, dim - 4, f_racconto, Color(0.8, 0.75, 0.64))
		n2.custom_minimum_size = Vector2(300, 0)
		n2.clip_text = true
		h2.add_child(n2)
		var pt := _lbl(("%d punto" if e["p"] == 1 else "%d punti") % e["p"], dim, f_titolo, ORO)
		pt.custom_minimum_size = Vector2(130, 0)
		h2.add_child(pt)
		dx.add_child(h2)
	rete.suono("fine")
