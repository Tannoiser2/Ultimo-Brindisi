extends SceneTree
## Genera tanti casi e controlla che siano tutti risolvibili con una sola soluzione.
func _init() -> void:
	var tot := 0
	var ok := 0
	var stat := {}
	for modo in ["sa", "nessuno"]:
		for num in range(4, 13):
			for s in 40:
				tot += 1
				var c := Caso.new()
				if c.genera(num, modo, s * 31 + num):
					ok += 1
					var k := c.indizi.filter(func(x): return x["tipo"] in ["tratto","capelli","categoria","piano","camino","lago","ora_esatta","dopo","prima","nascosta"]).size()
					stat[num] = stat.get(num, []) + [k]
				else:
					print("FALLITO n=", num, " modo=", modo, " seme=", s)
	print("ok ", ok, "/", tot)
	for k in stat:
		var a: Array = stat[k]
		print(k, ": indizi forensi medi ", a.reduce(func(x, y): return x + y, 0) / float(a.size()))
	var c2 := Caso.new()
	c2.genera(10, "sa", 7)
	print(c2.sol)
	for i in c2.n:
		print(c2.nome(i), " solo=", c2.giocatori[i]["solo"], " ", c2.giocatori[i]["pos"], " arma=", c2.giocatori[i]["arma"], " sa=", c2.giocatori[i]["sa"])
	print("vittima ", c2.vittima)
	for x in c2.indizi:
		print(x["id"], " ", x["testo"])
	print(c2.in_stanza)
	quit()
