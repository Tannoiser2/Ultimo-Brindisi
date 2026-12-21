extends SceneTree
## Screenshot delle schermate principali con 10 ospiti di prova.
var main
var passo := 0
var t := 0.0
func _init() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var dim := OS.get_environment("DIM")
	if dim != "":
		var p := dim.split("x")
		root.size = Vector2i(int(p[0]), int(p[1]))
	else:
		root.size = Vector2i(1920, 1080)

func foto(nome: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/foto/" + nome + ".png")
	print("foto ", nome)

func _process(d: float) -> bool:
	t += d
	match passo:
		0:
			if t > 1.0:
				for i in int(OS.get_environment("NUM") if OS.get_environment("NUM") != "" else "10"):
					main.aggiungi_bot()
				passo = 1
		1:
			if t > 2.5:
				foto("1_sala")
				main.inizia()
				passo = 2
		2:
			if t > 4.5:
				foto("2_aperitivo")
				main.avanti()
				passo = 3
		3:
			if t > 14.0:
				foto("3_indagine")
				main.villa.inquadra(main.villa.centro_stanza("salone"), 14.0, 0.6, -40.0)
				passo = 4
		4:
			if t > 16.0:
				foto("3b_vicino")
				for k in 4:
					main.avanti()
				passo = 5
		5:
			if t > 22.0:
				foto("4_accusa")
				main.avanti()
				Engine.time_scale = 1.0
				passo = 6
		6:
			if t > 31.0:
				foto("5_racconto")
				Engine.time_scale = 6.0
				passo = 7
		7:
			if main.pannello_esito.visible:
				Engine.time_scale = 1.0
				passo = 8
				t = 100.0
		8:
			if t > 101.5:
				foto("6_esito")
				return true
	return false
