extends SceneTree
## Partite automatiche: azioni casuali, domande, risposte, accuse. Controlla errori e dimensioni dello stato.
func _init() -> void:
	var nomi := ["Anna","Bruno","Carla","Dario","Elisa","Franco","Giulia","Marco","Paola","Renzo","Sara","Tino"]
	var max_seg := 0
	var max_tot := 0
	for partita in 30:
		var m := Motore.new()
		var num := 4 + partita % 9
		var modo: String = ["sa", "nessuno", "sorpresa"][partita % 3]
		assert(m.nuovo(nomi.slice(0, num), modo, 1000 + partita, 3))
		m.avanza()
		var rng := RandomNumberGenerator.new()
		rng.seed = partita
		while m.fase == "indagine":
			for i in m.n():
				while m.g[i]["azioni"] > 0:
					if rng.randf() < 0.5:
						m.atto(i, "cerca", Dati.ORDINE_STANZE[rng.randi() % 10])
					else:
						var a := (i + 1 + rng.randi() % (m.n() - 1)) % m.n()
						var q: String = m.DOMANDE.keys()[rng.randi() % 6]
						var before: int = m.g[i]["azioni"]
						m.atto(i, "chiedi", JSON.stringify({"a": a, "q": q, "h": 14 + rng.randi() % 5}))
						if m.g[i]["azioni"] == before:
							m.atto(i, "cerca", "salone")
				# rispondono alcune domande
			for d in m.domande.duplicate():
				if rng.randf() < 0.7:
					m.atto(d["a"], "rispondi", JSON.stringify({"id": d["id"], "o": rng.randi() % d["op"].size()}))
			m.passa_tempo(100.0)
			var tot := JSON.stringify(m.pubblico()).length()
			for i in m.n():
				var s := JSON.stringify(m.segreto(i))
				var z := Marshalls.raw_to_base64(s.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
				max_seg = max(max_seg, z.length())
				tot += z.length()
			max_tot = max(max_tot, tot)
			m.avanza()
		for i in m.n():
			m.atto(i, "accusa", JSON.stringify({"c": rng.randi() % m.n(), "a": "candelabro", "s": "salone", "o": 16}))
		m.avanza()
		assert(m.fase == "fine")
		var sv := JSON.parse_string(JSON.stringify(m.salva()))
		var m2 := Motore.new()
		assert(m2.carica(sv))
	print("segreto max (gzip base64) ", max_seg, " stato totale max ", max_tot)
	var m3 := Motore.new()
	m3.nuovo(nomi.slice(0, 8), "sa", 77, 3)
	var col: int = m3.caso.sol["colpevole"]
	print(JSON.stringify(m3.scheda(col), "  "))
	print(JSON.stringify(m3.scheda((col + 1) % 8), "  "))
	for q in m3.DOMANDE:
		print(q, " -> ", m3.opzioni(col, q, m3.caso.sol["ora"]))
	quit()
