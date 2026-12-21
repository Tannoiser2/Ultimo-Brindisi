class_name Villa
extends Node3D
## Il plastico 3D di Villa Ombrosa: piano terra davanti, primo piano dietro e rialzato (come un plastico a gradoni),
## il lago con la darsena, la neve. Le pedine dei giocatori restano ferme sul tavolo con il loro orientamento.
## Comandi: mouse (sinistro sposta, destro ruota/inclina, rotella zoom) e tocco su iPad
## (un dito sposta, due dita: pizzico = zoom, rotazione = ruota seguendo le dita, su e giù = inclina).

const ALTEZZA_PRIMO := 2.2
const MURO := 0.9

var font_titolo: Font
var font_testo: Font
var camera: Camera3D
var perno := Node3D.new()
var yaw := 0.0
var pitch := deg_to_rad(-52.0)
var distanza := 30.0
var giro_lento := false

var pedine: Array = []      # MeshInstance root per giocatore
var posti_pedine := {}      # stanza -> [indici]
var vittima: Node3D
var luce_delitto: OmniLight3D
var stanze_nodi := {}
var evidenza: MeshInstance3D

# tocco
var dita := {}
var base_centro := Vector2.ZERO
var base_dist := 0.0
var base_ang := 0.0
var trascina_mouse := 0  # 1 sposta, 2 ruota

func _ready() -> void:
	font_titolo = load("res://assets/font/Limelight-Regular.ttf")
	font_testo = load("res://assets/font/JosefinSans-Var.ttf")
	_ambiente()
	_terreno()
	for k in Dati.ORDINE_STANZE:
		_stanza(k)
	_atrio()
	add_child(perno)
	camera = Camera3D.new()
	camera.fov = 42
	camera.far = 300
	perno.add_child(camera)
	perno.position = Vector3(0, 0.5, -3.0)
	_aggiorna_camera()
	luce_delitto = OmniLight3D.new()
	luce_delitto.light_color = Color(1.0, 0.25, 0.2)
	luce_delitto.omni_range = 5.0
	luce_delitto.light_energy = 0.0
	add_child(luce_delitto)

func _process(d: float) -> void:
	if giro_lento:
		yaw += d * 0.06
		_aggiorna_camera()

# ------------------------------------------------------------------ costruzione

func _mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _box(dim: Vector3, pos: Vector3, mat: Material, padre: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = dim
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)
	return mi

func _cil(r: float, h: float, pos: Vector3, mat: Material, padre: Node = self, r2 := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0 else r2
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)
	return mi

func _sfera(r: float, pos: Vector3, mat: Material, padre: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)
	return mi

func _ambiente() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.72)
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = false
	we.environment = env
	add_child(we)
	var sole := DirectionalLight3D.new()
	sole.light_color = Color(1.0, 0.9, 0.78)
	sole.light_energy = 0.5
	sole.rotation_degrees = Vector3(-58, 28, 0)
	sole.shadow_enabled = true
	sole.shadow_opacity = 0.55
	add_child(sole)
	var luna := DirectionalLight3D.new()
	luna.light_color = Color(0.6, 0.7, 1.0)
	luna.light_energy = 0.18
	luna.rotation_degrees = Vector3(-35, -150, 0)
	add_child(luna)

func _terreno() -> void:
	# neve
	_box(Vector3(70, 0.4, 60), Vector3(0, -0.45, -2), _mat(Color(0.40, 0.44, 0.52), 0.95))
	# lago davanti
	var lago := _box(Vector3(70, 0.1, 22), Vector3(0, -0.22, 20), _mat(Color(0.10, 0.18, 0.28), 0.2, 0.1))
	lago.name = "Lago"
	# zoccolo della villa
	_box(Vector3(19, 0.25, 20.5), Vector3(0, -0.12, -2.5), _mat(Color(0.30, 0.27, 0.25)))
	# piano rialzato del primo piano
	_box(Vector3(19, ALTEZZA_PRIMO, 6), Vector3(0, ALTEZZA_PRIMO / 2 - 0.12, -10.5), _mat(Color(0.40, 0.36, 0.32)))
	# darsena con il telo
	var legno := _mat(Color(0.36, 0.24, 0.14))
	_box(Vector3(2.2, 0.2, 5.0), Vector3(4.5, -0.1, 11.0), legno)
	for zz in [9.0, 11.0, 13.0]:
		_cil(0.12, 1.0, Vector3(3.5, -0.4, zz), legno)
		_cil(0.12, 1.0, Vector3(5.5, -0.4, zz), legno)
	var telo := _box(Vector3(0.7, 0.18, 1.7), Vector3(4.5, 0.08, 12.0), _mat(Color(0.88, 0.86, 0.80)))
	telo.rotation_degrees.y = 12
	# vialetto
	_box(Vector3(1.2, 0.05, 5.5), Vector3(4.5, -0.22, 6.2), _mat(Color(0.5, 0.46, 0.4)))
	# alberi innevati intorno
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	var verde := _mat(Color(0.12, 0.26, 0.16))
	var neve := _mat(Color(0.62, 0.66, 0.74))
	var tronco := _mat(Color(0.28, 0.2, 0.13))
	for k in 34:
		var x := rng.randf_range(-30, 30)
		var z := rng.randf_range(-24, 8)
		if absf(x) < 11.5 and z > -15 and z < 8:
			continue
		var albero := Node3D.new()
		albero.position = Vector3(x, -0.25, z)
		add_child(albero)
		var s := rng.randf_range(0.8, 1.4)
		_cil(0.15 * s, 0.8 * s, Vector3(0, 0.4 * s, 0), tronco, albero)
		_cil(1.1 * s, 1.8 * s, Vector3(0, 1.6 * s, 0), verde, albero, 0.05)
		_cil(0.5 * s, 0.6 * s, Vector3(0, 2.4 * s, 0), neve, albero, 0.02)

func _y(k: String) -> float:
	return ALTEZZA_PRIMO if Dati.STANZE[k]["piano"] == 1 else 0.0

func _stanza(k: String) -> void:
	var s: Dictionary = Dati.STANZE[k]
	var nodo := Node3D.new()
	nodo.name = k
	nodo.position = Vector3(s["x"], _y(k), s["z"])
	add_child(nodo)
	stanze_nodi[k] = nodo
	var w: float = s["w"]
	var d: float = s["d"]
	var col: Color = s["colore"]
	# pavimento (parquet o marmo)
	var pav := col.lerp(Color(0.55, 0.42, 0.28), 0.55) if k != "cucina" else Color(0.70, 0.66, 0.58)
	if k == "serra":
		pav = Color(0.55, 0.52, 0.46)
	_box(Vector3(w - 0.1, 0.12, d - 0.1), Vector3(0, 0.06, 0), _mat(pav, 0.7), nodo)
	# tappeto del colore della stanza
	_box(Vector3(w * 0.55, 0.02, d * 0.5), Vector3(0, 0.13, 0.2), _mat(col, 0.95), nodo)
	# muri bassi (cornice da plastico)
	var muro := _mat(Color(0.64, 0.57, 0.47) if k != "serra" else Color(0.75, 0.88, 0.85, 0.35), 0.9)
	if k == "serra":
		muro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var t := 0.14
	_box(Vector3(w, MURO, t), Vector3(0, MURO / 2, -d / 2 + t / 2), muro, nodo)
	_box(Vector3(t, MURO, d), Vector3(-w / 2 + t / 2, MURO / 2, 0), muro, nodo)
	_box(Vector3(t, MURO, d), Vector3(w / 2 - t / 2, MURO / 2, 0), muro, nodo)
	# muro davanti più basso, con una porta
	_box(Vector3(w * 0.36, MURO * 0.4, t), Vector3(-w * 0.32, MURO * 0.2, d / 2 - t / 2), muro, nodo)
	_box(Vector3(w * 0.36, MURO * 0.4, t), Vector3(w * 0.32, MURO * 0.2, d / 2 - t / 2), muro, nodo)
	# tende: azzurre se la stanza dà sul lago, rosse altrimenti (come negli indizi)
	var tenda := _mat(Color(0.30, 0.48, 0.80) if s["lago"] else Color(0.70, 0.14, 0.14), 0.95)
	for xx in [-w / 4, w / 4]:
		_box(Vector3(0.7, MURO * 1.1, 0.06), Vector3(xx, MURO * 0.6, -d / 2 + 0.2), tenda, nodo)
	# camino
	if s["camino"]:
		var pietra := _mat(Color(0.46, 0.42, 0.38))
		var cx := -w / 2 + 0.45
		_box(Vector3(0.55, 1.15, 1.4), Vector3(cx, 0.6, -0.2), pietra, nodo)
		var brace := _mat(Color(1.0, 0.45, 0.12))
		brace.emission_enabled = true
		brace.emission = Color(1.0, 0.38, 0.1)
		brace.emission_energy_multiplier = 1.2
		_box(Vector3(0.12, 0.35, 0.7), Vector3(cx + 0.24, 0.32, -0.2), brace, nodo)
		var fuoco := OmniLight3D.new()
		fuoco.light_color = Color(1.0, 0.6, 0.3)
		fuoco.light_energy = 0.6
		fuoco.omni_range = 3.0
		fuoco.position = Vector3(cx + 0.8, 0.6, -0.2)
		nodo.add_child(fuoco)
	_arredi(k, nodo, w, d)
	# nome della stanza steso sul pavimento
	var l := Label3D.new()
	l.text = s["nome"].to_upper()
	l.font = font_titolo
	l.font_size = 96
	var larga := font_titolo.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	l.pixel_size = minf(0.0042, (w - 0.5) / maxf(larga, 1.0))
	l.outline_size = 18
	l.modulate = Color(0.98, 0.88, 0.58)
	l.outline_modulate = Color(0.08, 0.05, 0.03)
	l.rotation_degrees.x = -90
	l.position = Vector3(0, 0.16, d / 2 - 0.5)
	nodo.add_child(l)

func _arredi(k: String, n: Node3D, w: float, d: float) -> void:
	var legno := _mat(Color(0.32, 0.19, 0.10), 0.6)
	var scuro := _mat(Color(0.12, 0.09, 0.07), 0.5)
	var oro := _mat(Color(0.80, 0.64, 0.30), 0.35, 0.6)
	var stoffa := _mat(Color(0.45, 0.10, 0.12), 0.95)
	match k:
		"salone":
			_box(Vector3(2.2, 0.45, 0.8), Vector3(0.5, 0.35, -1.3), stoffa, n)
			_box(Vector3(2.2, 0.5, 0.2), Vector3(0.5, 0.6, -1.7), stoffa, n)
			_box(Vector3(0.8, 0.45, 0.8), Vector3(2.4, 0.35, -0.6), stoffa, n)
			_cil(0.45, 0.4, Vector3(0.6, 0.3, -0.2), legno, n)
			_box(Vector3(0.8, 1.6, 0.4), Vector3(2.9, 0.9, 1.3), legno, n)  # orologio a pendolo
			_sfera(0.14, Vector3(2.9, 1.4, 1.52), oro, n)
		"pranzo":
			_box(Vector3(3.2, 0.12, 1.1), Vector3(0, 0.8, -0.3), legno, n)
			for xx in [-1.3, 1.3]:
				_cil(0.08, 0.7, Vector3(xx, 0.45, -0.3), legno, n)
			for xx in [-1.1, -0.35, 0.4, 1.15]:
				_box(Vector3(0.4, 0.5, 0.4), Vector3(xx, 0.4, 0.55), stoffa, n)
				_box(Vector3(0.4, 0.5, 0.4), Vector3(xx, 0.4, -1.15), stoffa, n)
			_cil(0.06, 0.4, Vector3(-0.8, 1.06, -0.3), oro, n)
			_cil(0.06, 0.4, Vector3(0.8, 1.06, -0.3), oro, n)
		"biblioteca":
			for xx in [-0.6, 0.6, 1.8]:
				var sc := _box(Vector3(1.1, 1.7, 0.35), Vector3(xx, 0.95, -d / 2 + 0.35), legno, n)
				for r in 4:
					_box(Vector3(1.0, 0.25, 0.3), Vector3(0, -0.6 + r * 0.38, 0.03), _mat(Color.from_hsv(fmod(xx * 0.37 + r * 0.21, 1.0), 0.5, 0.45)), sc)
			_box(Vector3(1.0, 0.1, 1.0), Vector3(0.8, 0.7, 0.6), legno, n)
			_box(Vector3(0.6, 0.5, 0.6), Vector3(-0.5, 0.35, 0.7), stoffa, n)
		"cucina":
			_box(Vector3(1.6, 0.9, 0.8), Vector3(-1.4, 0.5, -1.4), scuro, n)
			_box(Vector3(2.0, 0.1, 1.0), Vector3(0.8, 0.8, 0.1), legno, n)
			_cil(0.25, 0.3, Vector3(-1.0, 1.1, -1.4), _mat(Color(0.7, 0.45, 0.25), 0.3, 0.7), n)
			_box(Vector3(0.6, 1.6, 0.4), Vector3(2.0, 0.9, -1.6), legno, n)
		"serra":
			var verde := _mat(Color(0.18, 0.42, 0.18))
			for p in [Vector3(-1.5, 0, -1.0), Vector3(-0.5, 0, -1.2), Vector3(1.2, 0, -1.1), Vector3(1.6, 0, 0.6), Vector3(-1.6, 0, 0.8)]:
				_cil(0.25, 0.35, p + Vector3(0, 0.3, 0), _mat(Color(0.6, 0.3, 0.2)), n)
				_sfera(0.45, p + Vector3(0, 0.85, 0), verde, n)
			_sfera(0.12, Vector3(1.2, 1.3, -1.1), _mat(Color(0.9, 0.6, 0.9)), n)
		"biliardo":
			_box(Vector3(2.4, 0.2, 1.3), Vector3(0.4, 0.8, 0.0), _mat(Color(0.08, 0.40, 0.18)), n)
			_box(Vector3(2.6, 0.12, 1.5), Vector3(0.4, 0.68, 0.0), legno, n)
			for p2 in [Vector3(-0.6, 0.38, -0.5), Vector3(1.4, 0.38, -0.5), Vector3(-0.6, 0.38, 0.5), Vector3(1.4, 0.38, 0.5)]:
				_cil(0.08, 0.62, Vector3(p2.x, 0.31, p2.z), legno, n)
			_sfera(0.05, Vector3(0.0, 0.95, 0.1), _mat(Color.WHITE), n)
			_sfera(0.05, Vector3(0.7, 0.95, -0.2), _mat(Color(0.8, 0.1, 0.1)), n)
		"musica":
			_box(Vector3(1.6, 0.9, 1.1), Vector3(0.6, 0.55, -0.8), scuro, n)
			_box(Vector3(1.6, 0.06, 0.4), Vector3(0.6, 0.75, -0.1), _mat(Color(0.95, 0.93, 0.88)), n)
			_cil(0.3, 0.15, Vector3(-1.2, 0.9, -1.4), oro, n, 0.05)
			_box(Vector3(0.5, 0.6, 0.5), Vector3(-1.2, 0.4, -1.4), legno, n)
		"studio":
			_box(Vector3(1.8, 0.1, 0.9), Vector3(0.5, 0.8, -0.6), legno, n)
			_box(Vector3(1.7, 0.7, 0.8), Vector3(0.5, 0.4, -0.6), legno, n)
			_box(Vector3(0.5, 0.7, 0.5), Vector3(0.5, 0.45, 0.2), stoffa, n)
			_box(Vector3(0.35, 0.05, 0.25), Vector3(0.3, 0.88, -0.6), _mat(Color(0.95, 0.93, 0.85)), n)
		"camera":
			_box(Vector3(1.6, 0.5, 2.0), Vector3(0.6, 0.35, -0.9), _mat(Color(0.85, 0.82, 0.76)), n)
			_box(Vector3(1.6, 0.9, 0.15), Vector3(0.6, 0.6, -1.9), legno, n)
			_box(Vector3(1.4, 0.1, 1.0), Vector3(0.6, 0.62, -0.5), stoffa, n)
			_box(Vector3(0.45, 0.5, 0.45), Vector3(1.75, 0.35, -1.5), legno, n)
		"galleria":
			for xx in [-1.4, -0.2, 1.0]:
				var q := _box(Vector3(0.9, 1.1, 0.08), Vector3(xx, 1.0, -d / 2 + 0.2), oro, n)
				_box(Vector3(0.72, 0.9, 0.04), Vector3(0, 0, 0.04), _mat(Color.from_hsv(fmod(xx + 2.0, 1.0) * 0.1 + 0.05, 0.5, 0.35)), q)
			_box(Vector3(0.12, 1.4, 0.6), Vector3(1.6, 0.8, 0.6), legno, n)  # cavalletto col ritratto
			_box(Vector3(0.06, 0.9, 0.7), Vector3(1.55, 1.2, 0.6), _mat(Color(0.85, 0.78, 0.6)), n)

func _atrio() -> void:
	# atrio con lo scalone che porta al primo piano
	var marmo := _mat(Color(0.58, 0.56, 0.53), 0.5)
	_box(Vector3(6.9, 0.1, 3.9), Vector3(0, 0.05, -4.5), marmo)
	var gr := _mat(Color(0.45, 0.12, 0.14))
	for i in 8:
		var h := (i + 1) * ALTEZZA_PRIMO / 8.0
		_box(Vector3(2.2, h, 0.45), Vector3(0, h / 2, -2.9 - i * 0.45), gr if i % 2 == 0 else _mat(Color(0.5, 0.15, 0.16)))
	var l := Label3D.new()
	l.text = "ATRIO"
	l.font = font_titolo
	l.font_size = 64
	l.pixel_size = 0.0042
	l.outline_size = 14
	l.modulate = Color(0.85, 0.78, 0.6, 0.8)
	l.outline_modulate = Color(0.08, 0.05, 0.03)
	l.rotation_degrees.x = -90
	l.position = Vector3(-2.3, 0.12, -3.2)
	add_child(l)

# ------------------------------------------------------------------ pedine

func crea_pedine(lista: Array) -> void:
	for p in pedine:
		p.queue_free()
	pedine.clear()
	posti_pedine.clear()
	for i in lista.size():
		var col: Color = Dati.COLORI[i % Dati.COLORI.size()]
		var root := Node3D.new()
		add_child(root)
		var m := _mat(col, 0.55)
		_cil(0.24, 0.1, Vector3(0, 0.05, 0), _mat(col.darkened(0.35), 0.6), root)
		_cil(0.17, 0.55, Vector3(0, 0.38, 0), m, root, 0.11)
		_sfera(0.14, Vector3(0, 0.78, 0), m, root)
		var l := Label3D.new()
		l.text = str(lista[i])
		l.font = font_testo
		l.font_size = 64
		l.pixel_size = 0.0036
		l.outline_size = 18
		l.modulate = Color(1, 0.97, 0.9)
		l.outline_modulate = col.darkened(0.6)
		l.position = Vector3(0, 1.08, 0)
		root.add_child(l)
		root.set_meta("etichetta", l)
		pedine.append(root)
		root.set_meta("stanza", "")
		posiziona(i, "salone", false)
	_rimetti("salone", false)

func _slot(k: String, j: int, tot: int) -> Vector3:
	var s: Dictionary = Dati.STANZE[k]
	var cols := mini(tot, 4)
	var righe := int(ceil(tot / 4.0))
	var cx := (j % 4) - (cols - 1) / 2.0
	var rz := int(j / 4) - (righe - 1) / 2.0
	return Vector3(s["x"] + cx * 0.85, _y(k) + 0.12, s["z"] + 0.35 + rz * 0.9)

func posiziona(i: int, k: String, anima := true) -> void:
	if i < 0 or i >= pedine.size() or not Dati.STANZE.has(k):
		return
	var vecchia: String = pedine[i].get_meta("stanza")
	if vecchia != "" and posti_pedine.has(vecchia):
		posti_pedine[vecchia].erase(i)
	if not posti_pedine.has(k):
		posti_pedine[k] = []
	if not posti_pedine[k].has(i):
		posti_pedine[k].append(i)
	pedine[i].set_meta("stanza", k)
	if vecchia != "" and vecchia != k:
		_rimetti(vecchia, anima)
	_rimetti(k, anima, i)

func _rimetti(k: String, anima: bool, saltella := -1) -> void:
	if not posti_pedine.has(k):
		return
	var l: Array = posti_pedine[k]
	for j in l.size():
		var p: Node3D = pedine[l[j]]
		var dest := _slot(k, j, l.size())
		var et: Label3D = p.get_meta("etichetta")
		et.position.y = 1.08 + (0.34 if j % 2 == 1 else 0.0)
		if anima and p.is_inside_tree():
			var tw := create_tween()
			if l[j] == saltella:
				var mezzo := (p.position + dest) / 2.0 + Vector3(0, 1.6, 0)
				tw.tween_property(p, "position", mezzo, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_property(p, "position", dest, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			else:
				tw.tween_property(p, "position", dest, 0.4).set_trans(Tween.TRANS_SINE)
		else:
			p.position = dest

## pedina del Conte (per il racconto finale)
func mostra_vittima(k: String) -> void:
	if vittima == null:
		vittima = Node3D.new()
		add_child(vittima)
		var nero := _mat(Color(0.08, 0.08, 0.1), 0.4)
		_cil(0.26, 0.1, Vector3(0, 0.05, 0), _mat(Color(0.85, 0.7, 0.3), 0.3, 0.7), vittima)
		_cil(0.19, 0.62, Vector3(0, 0.41, 0), nero, vittima, 0.12)
		_sfera(0.15, Vector3(0, 0.86, 0), _mat(Color(0.9, 0.85, 0.75)), vittima)
		var l := Label3D.new()
		l.text = "Il Conte"
		l.font = font_titolo
		l.font_size = 64
		l.pixel_size = 0.0045
		l.outline_size = 16
		l.modulate = Color(1, 0.9, 0.6)
		l.outline_modulate = Color.BLACK
		l.position = Vector3(0, 1.2, 0)
		vittima.add_child(l)
	if k == "":
		vittima.visible = false
		return
	vittima.visible = true
	var s: Dictionary = Dati.STANZE[k]
	var dest := Vector3(s["x"] - 1.2, _y(k) + 0.12, s["z"] - 0.9)
	var tw := create_tween()
	tw.tween_property(vittima, "position", dest, 0.6).set_trans(Tween.TRANS_SINE)

func vittima_a_terra() -> void:
	if vittima:
		var tw := create_tween()
		tw.tween_property(vittima, "rotation_degrees:z", 88.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func illumina_delitto(k: String, on: bool) -> void:
	if k == "" or not on:
		luce_delitto.light_energy = 0.0
		return
	var s: Dictionary = Dati.STANZE[k]
	luce_delitto.position = Vector3(s["x"], _y(k) + 2.2, s["z"])
	var tw := create_tween()
	tw.tween_property(luce_delitto, "light_energy", 3.0, 0.8)

func evidenzia(k: String) -> void:
	if evidenza == null:
		var m := _mat(Color(1.0, 0.85, 0.4, 0.28))
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		evidenza = _box(Vector3(1, 0.05, 1), Vector3.ZERO, m)
	if k == "":
		evidenza.visible = false
		return
	var s: Dictionary = Dati.STANZE[k]
	evidenza.visible = true
	evidenza.scale = Vector3(s["w"], 1, s["d"])
	evidenza.position = Vector3(s["x"], _y(k) + 0.2, s["z"])

func raddrizza_vittima() -> void:
	if vittima:
		vittima.rotation_degrees.z = 0

# ------------------------------------------------------------------ camera e comandi

func _aggiorna_camera() -> void:
	pitch = clampf(pitch, deg_to_rad(-85), deg_to_rad(-18))
	distanza = clampf(distanza, 8.0, 60.0)
	perno.rotation = Vector3(0, yaw, 0)
	camera.position = Vector3(0, -sin(pitch) * distanza, cos(pitch) * distanza)
	camera.look_at(perno.global_position, Vector3.UP)

func inquadra(centro: Vector3, dist: float, y := 0.0, p := -52.0) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(perno, "position", centro, 1.0).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(v: float): distanza = v; _aggiorna_camera(), distanza, dist, 1.0)
	tw.tween_method(func(v: float): yaw = v; _aggiorna_camera(), yaw, y, 1.0)
	tw.tween_method(func(v: float): pitch = v; _aggiorna_camera(), pitch, deg_to_rad(p), 1.0)

func centro_stanza(k: String) -> Vector3:
	var s: Dictionary = Dati.STANZE[k]
	return Vector3(s["x"], _y(k), s["z"])

func _sposta(delta_schermo: Vector2) -> void:
	var f := distanza / 900.0
	var destra := Vector3(cos(yaw), 0, -sin(yaw))
	var avanti := Vector3(sin(yaw), 0, cos(yaw))
	perno.position -= (destra * delta_schermo.x + avanti * delta_schermo.y) * f
	perno.position.x = clampf(perno.position.x, -18, 18)
	perno.position.z = clampf(perno.position.z, -20, 14)
	_aggiorna_camera()

func _ripristina_gesto() -> void:
	var l := dita.values()
	if l.size() >= 2:
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		base_centro = (a + b) / 2.0
		base_dist = maxf(a.distance_to(b), 1.0)
		base_ang = (b - a).angle()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			dita[ev.index] = ev.position
		else:
			dita.erase(ev.index)
		giro_lento = false
		_ripristina_gesto()
		return
	if ev is InputEventScreenDrag:
		if not dita.has(ev.index):
			dita[ev.index] = ev.position
			_ripristina_gesto()
			return
		if dita.size() == 1:
			var prima: Vector2 = dita[ev.index]
			dita[ev.index] = ev.position
			_sposta(ev.position - prima)
			return
		dita[ev.index] = ev.position
		var l := dita.values()
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		var centro := (a + b) / 2.0
		var dist := maxf(a.distance_to(b), 1.0)
		var ang := (b - a).angle()
		distanza *= base_dist / dist
		# la mappa ruota nello stesso verso delle dita
		yaw += wrapf(ang - base_ang, -PI, PI)
		pitch -= (centro.y - base_centro.y) * 0.004
		base_centro = centro
		base_dist = dist
		base_ang = ang
		_aggiorna_camera()
		return
	# mouse vero (i tocchi emulati come mouse si ignorano)
	if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			distanza *= 0.9
			_aggiorna_camera()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			distanza *= 1.1
			_aggiorna_camera()
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			trascina_mouse = 1 if ev.pressed else 0
			giro_lento = false
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			trascina_mouse = 2 if ev.pressed else 0
			giro_lento = false
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if trascina_mouse == 1:
			_sposta(ev.relative)
		elif trascina_mouse == 2:
			yaw -= ev.relative.x * 0.006
			pitch -= ev.relative.y * 0.004
			_aggiorna_camera()
	elif ev is InputEventMagnifyGesture:
		distanza /= ev.factor
		_aggiorna_camera()
	elif ev is InputEventPanGesture:
		_sposta(ev.delta * 8.0)
