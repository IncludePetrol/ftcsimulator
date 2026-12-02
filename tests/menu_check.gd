extends SceneTree
## Menu di pausa a tutto schermo: sezioni, volumi sui bus audio, cambio dei tasti della tastiera.
##   Godot_v4.6.2-stable_win64.exe --path . -s res://tests/menu_check.gd -- C:/cartella/foto
## Salva e rimette a posto parametri.cfg e comandi.cfg (non tocca le impostazioni vere).

var main: Node
var ok := true
var cartella := ""
var _backup := {}
const FILE := ["user://parametri.cfg", "user://comandi.cfg"]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	cartella = a[0] if a.size() > 0 else ""
	for f in FILE:
		_backup[f] = FileAccess.get_file_as_bytes(f) if FileAccess.file_exists(f) else null
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	_continua.call_deferred()


func _verifica(cond: bool, msg: String) -> void:
	print(("OK    " if cond else "ERRORE ") + msg)
	ok = ok and cond


func _attendi(s: float) -> void:
	await create_timer(s).timeout


func _foto(nome: String) -> void:
	if cartella == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(cartella + "/" + nome + ".png")


func _tasto(k: Key, premuto: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = premuto
	Input.parse_input_event(ev)


func _continua() -> void:
	await _attendi(0.6)
	var ui = main.ui
	var par = root.get_node("Parametri")
	var ir = main.input_reader
	ir.ripristina_tasti()

	# --- bus audio
	_verifica(main.audio.bus == "Motori", "suoni del robot sul bus Motori (%s)" % main.audio.bus)
	_verifica(main.musica.bus == "Musica", "musica sul bus Musica (%s)" % main.musica.bus)
	var i_mot := AudioServer.get_bus_index("Motori")
	var i_mus := AudioServer.get_bus_index("Musica")
	_verifica(AudioServer.get_bus_send(i_mot) == "Palestra" and AudioServer.get_bus_send(AudioServer.get_bus_index("Palestra")) == "Effetti",
			"Motori -> Palestra -> Effetti -> Master")

	# --- menu di pausa
	main.get_tree().paused = true
	ui.apri_menu("libera")
	await _attendi(0.3)
	var vs: Vector2 = root.get_visible_rect().size
	_verifica(ui.menu.get_global_rect().size.is_equal_approx(vs), "menu a tutto schermo (%s su %s)" % [ui.menu.get_global_rect().size, vs])
	_verifica(ui._voci_menu["riprendi"].has_focus(), "focus su RIPRENDI all'apertura")
	await _foto("menu_pausa")
	for id in ui._sezioni:
		ui._scegli(id)
		await _attendi(0.25)
		var f = root.gui_get_focus_owner()
		_verifica(ui._destra.visible and ui._sezioni[id].visible and f != null and ui._sezioni[id].is_ancestor_of(f),
				"sezione %s: visibile, focus nel contenuto" % id)
		await _foto("menu_" + id)

	# --- volumi: lo slider cambia subito il bus
	ui._scegli("audio")
	var s_mot: HSlider = ui._slider_audio["volume_motori"][0]
	s_mot.value = 0.5
	_verifica(absf(AudioServer.get_bus_volume_db(i_mot) - linear_to_db(0.25)) < 0.1, "slider Robot 50%% -> bus Motori %.1f dB" % AudioServer.get_bus_volume_db(i_mot))
	var s_mus: HSlider = ui._slider_audio["volume_musica"][0]
	s_mus.value = 0.0
	_verifica(AudioServer.is_bus_mute(i_mus), "slider Musica a 0 -> bus Musica muto")
	s_mus.value = 1.0
	_verifica(not AudioServer.is_bus_mute(i_mus) and absf(AudioServer.get_bus_volume_db(i_mus)) < 0.1, "slider Musica 100% -> 0 dB")

	# --- cambio di un tasto della tastiera
	ui._scegli("comandi")
	await _attendi(0.2)
	ui._cattura("tastiera", "avanti")
	await _attendi(0.4)
	_tasto(KEY_I, true)
	_tasto(KEY_I, false)
	await _attendi(0.1)
	_verifica(ir.tasti["avanti"] == KEY_I, "avanti ora su I (%s)" % ir.etichetta_tasto("avanti"))
	_verifica(ui._cmd_btn["t:avanti"].text == "I", "tabella aggiornata (%s)" % ui._cmd_btn["t:avanti"].text)
	# tasto gia' usato: si scambiano
	await _attendi(0.4)
	ui._cattura("tastiera", "avanti")
	await _attendi(0.4)
	_tasto(KEY_S, true)
	_tasto(KEY_S, false)
	await _attendi(0.1)
	_verifica(ir.tasti["avanti"] == KEY_S and ir.tasti["indietro"] == KEY_I, "S gia' di 'indietro': scambiati (avanti %s, indietro %s)" % [ir.etichetta_tasto("avanti"), ir.etichetta_tasto("indietro")])
	# tasto fisso rifiutato, Esc annulla senza chiudere il menu
	await _attendi(0.4)
	ui._cattura("tastiera", "vista")
	await _attendi(0.4)
	_tasto(KEY_F11, true)
	_tasto(KEY_F11, false)
	await _attendi(0.1)
	_verifica(ir.tasti["vista"] == KEY_V and ui.rimappa_attiva(), "F11 (fisso) rifiutato, si aspetta ancora")
	_tasto(KEY_ESCAPE, true)
	await _attendi(0.1)
	_tasto(KEY_ESCAPE, false)
	await _attendi(0.5)
	_verifica(not ui.rimappa_attiva() and ui.menu_aperto, "Esc annulla il cambio e il menu resta aperto")
	# il tasto nuovo guida davvero
	ui.chiudi_menu()
	main.get_tree().paused = false
	await _attendi(0.1)
	_tasto(KEY_S, true)
	await _attendi(0.05)
	var inp: Dictionary = ir.leggi()
	_tasto(KEY_S, false)
	_verifica(inp["left_y"] < -0.5, "con S premuto il robot va avanti (left_y %.1f)" % inp["left_y"])
	# su un file nuovo i tasti restano
	var ir2 = load("res://scripts/input_reader.gd").new()
	_verifica(ir2.tasti["avanti"] == KEY_S, "tasti salvati in comandi.cfg")
	ir.ripristina_tasti()
	_verifica(ir.tasti["avanti"] == KEY_W, "tastiera predefinita: avanti di nuovo su W")

	# --- opzioni dal menu principale
	main.get_tree().paused = true
	ui.apri_menu("libera", true)
	await _attendi(0.2)
	_verifica(ui._menu_titolo.text == "OPZIONI" and not ui._voci_menu["ricomincia"].visible and ui._voci_menu["riprendi"].text == "INDIETRO",
			"aperto dal menu principale: OPZIONI, senza Ricomincia")
	ui.chiudi_menu()

	for f in FILE:
		if _backup[f] == null:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		else:
			var fa := FileAccess.open(f, FileAccess.WRITE)
			fa.store_buffer(_backup[f])
			fa.close()
	print("TUTTO OK" if ok else "CI SONO ERRORI")
	quit(0 if ok else 1)
