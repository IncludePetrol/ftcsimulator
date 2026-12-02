extends SceneTree
## Classifiche (una voce per pilota, prime 10) e partenza nella LOADING ZONE.
##   Godot_v4.6.2-stable_win64.exe --path . -s res://tests/classifica_check.gd -- C:/cartella/foto
## Non scrive nella classifica vera: la parte "pura" usa dati finti, la foto usa quelli salvati.

var main: Node
var par: Node
var ok := true
var cartella := ""
# caricati a runtime: questo script si compila prima degli autoload
var Cl
var Pu
var Ca


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	cartella = a[0] if a.size() > 0 else ""
	main = load("res://scenes/main.tscn").instantiate()
	Cl = load("res://scripts/classifica.gd")
	Pu = load("res://scripts/punteggio.gd")
	Ca = load("res://scripts/field.gd")
	_prova_doppioni()
	root.add_child(main)
	par = root.get_node("Parametri")
	DisplayServer.window_set_size(Vector2i(1600, 900))
	_continua.call_deferred()


func _verifica(cond: bool, msg: String) -> void:
	print(("OK    " if cond else "ERRORE ") + msg)
	ok = ok and cond


func _prova_doppioni() -> void:
	var l := [
		{"nome": "Anna", "valore": 30.0}, {"nome": "anna ", "valore": 41.0}, {"nome": "Bo", "valore": 12.0},
		{"nome": "ANNA", "valore": 8.0}, {"nome": "Ciro", "valore": 41.0}, {"nome": "Bo", "valore": 19.0},
	]
	var alto: Array = Cl.migliori_per_pilota(l, false)
	_verifica(alto.size() == 3, "punti: 3 piloti distinti (%d)" % alto.size())
	_verifica(alto[0]["valore"] == 41.0 and alto[2]["nome"] == "Bo" and alto[2]["valore"] == 19.0, "punti: tenuto il migliore di ognuno")
	var basso: Array = Cl.migliori_per_pilota(l, true)
	_verifica(Cl.chiave(basso[0]["nome"]) == "anna" and basso[0]["valore"] == 8.0, "tempo: vince il piu' basso, uno per pilota")
	var molti := []
	for i in 25:
		molti.append({"nome": "P%d" % (i % 14), "valore": float(i)})
	_verifica(Cl.migliori_per_pilota(molti, false).size() == 14, "25 risultati di 14 piloti -> 14 voci")


func _attendi(s: float) -> void:
	await create_timer(s).timeout


func _continua() -> void:
	await _attendi(0.5)
	var sfida_prima: String = par.sfida
	for id in ["percorso", "tutorial", "raccolta"]:
		par.sfida = id
		main.ricomincia()
		await _attendi(0.6)
		var dentro: bool = Pu.robot_in_zona(main.sfide.angoli_robot(), Pu.LOADING[main.sfide.alleanza])
		var p: Vector3 = main.robot.global_position
		print("      %s: robot in (%.2f, %.2f), alleanza %s" % [id, p.x, p.z, main.sfide.alleanza])
		_verifica(dentro == (id != "raccolta"), "%s: partenza %s la LOADING ZONE" % [id, "dentro" if id != "raccolta" else "fuori (centro parete)"])
		_verifica(absf(p.x) < Ca.HALF and absf(p.z) < Ca.HALF, "%s: robot dentro il campo" % id)
	par.sfida = sfida_prima
	main.ricomincia()

	# pannello classifica del menu principale
	main._apri_titolo()
	await _attendi(0.3)
	var brani: Array = main.musica._brani
	_verifica(brani.any(func(b): return b.contains("/menu/")), "musica del menu caricata (%s)" % ", ".join(brani.map(func(b): return b.get_file())))
	main.titolo._mostra_classifica()
	await _attendi(0.8)
	var tab = null
	for c in main.titolo._contenuto.get_children():
		if c.has_method("mostra"):
			tab = c
	_verifica(tab != null, "tabella nel menu principale")
	if tab:
		var righe: int = tab._locale.get_child_count() / 3
		var attese: int = mini(10, Cl.voci(tab.sfida).size())
		_verifica(righe == maxi(1, attese), "classifica locale: %d righe (attese %d)" % [righe, attese])
		if cartella != "":
			tab.mostra("percorso")
			await _attendi(0.3)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(cartella + "/classifica.png")
	print("TUTTO OK" if ok else "CI SONO ERRORI")
	quit(0 if ok else 1)
