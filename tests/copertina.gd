extends SceneTree
## Render della villa per la copertina della ludoteca (senza interfaccia).
var main
var t := 0.0
var fatto := 0
func _init() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(1600, 900)
func _process(d: float) -> bool:
	t += d
	if fatto == 0 and t > 1.0:
		for i in 8:
			main.aggiungi_bot()
		main.inizia()
		main.ui.visible = false
		main.villa.giro_lento = false
		fatto = 1
	if fatto == 1 and t > 1.5:
		for i in main.motore.n():
			main.villa.posiziona(i, ["salone", "biblioteca", "studio", "serra", "salone", "pranzo", "camera", "salone"][i], false)
		main.villa.mostra_vittima("studio")
		main.villa.illumina_delitto("studio", true)
		main.villa.inquadra(Vector3(-1.0, 0.8, -4.0), 21.0, 0.55, -38.0)
		fatto = 2
	if fatto == 2 and t > 4.0:
		root.get_texture().get_image().save_png("/tmp/copertina_render.png")
		return true
	return false
