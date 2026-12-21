extends SceneTree
## Misura lo stato pubblico (deve stare sotto i 20000 caratteri della regola comune di Firebase).
func _init() -> void:
	var nomi := ["Anna","Bruno","Carla","Dario","Elisa","Franco","Giulia","Marco","Paola","Renzo","Sara","Tino"]
	var m := Motore.new()
	m.nuovo(nomi, "sa", 5, 4)
	var d := {"v": 1, "fase": m.fase, "pub": m.pubblico(), "orario": "20:00", "sedi": {}}
	print("pubblico 12 giocatori: ", JSON.stringify(d).length())
	m.fase = "fine"
	m.concludi()
	d["pub"] = m.pubblico()
	print("pubblico a fine partita: ", JSON.stringify(d).length())
	quit()
