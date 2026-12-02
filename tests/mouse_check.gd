extends SceneTree
## Clic veri col mouse sul menu (serve una finestra):
##   Godot_v4.6.2-stable_win64.exe --path . -s res://tests/mouse_check.gd
var main: Node
var t := 0.0
var passo := 0
var chk: CheckBox
var stato_prima := Vector2.ZERO
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _clic(c: Control) -> void:
	var centro: Vector2 = c.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = centro
	m.global_position = centro
	root.push_input(m)
	for premuto in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = premuto
		e.position = centro
		e.global_position = centro
		root.push_input(e)
func _process(dt: float) -> bool:
	t += dt
	if passo == 0 and t > 1.0:
		passo = 1
		main.get_tree().paused = true
		main.ui.apri_menu("libera")
		main.ui._scegli("grafica")   # la casella della linea di mira e' in Grafica e pannelli
	elif passo == 1 and t > 1.5:
		passo = 2
		chk = main.ui._chk_mirino
		print("casella linea di mira prima: ", chk.button_pressed, " su schermo: ", root.get_visible_rect().encloses(chk.get_global_rect()))
		_clic(chk)
	elif passo == 2 and t > 1.8:
		passo = 3
		print("casella linea di mira dopo il clic: ", chk.button_pressed)
		_clic(chk)   # rimetti com'era
		for c in main.ui.menu.find_children("*", "Button", true, false):
			if (c as Button).text.strip_edges().to_lower() == "riprendi":
				_clic(c)
	elif passo == 3 and t > 2.2:
		print("MOUSE: clic su Riprendi -> menu ", "CHIUSO (ok)" if not main.ui.menu_aperto else "ancora aperto")
		passo = 4
		# trascina il pannello HUD di (+300, +150)
		var hud: Control = main.ui.pannelli["hud"]
		stato_prima = hud.position
		var a := hud.get_global_rect().get_center()
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = a
		ev.global_position = a
		root.push_input(ev)
		for k in 6:
			var m := InputEventMouseMotion.new()
			m.position = a + Vector2(50, 25) * (k + 1)
			m.global_position = m.position
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(m)
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT
		up.pressed = false
		up.position = a + Vector2(300, 150)
		up.global_position = up.position
		root.push_input(up)
	elif passo == 4 and t > 2.6:
		var hud: Control = main.ui.pannelli["hud"]
		print("MOUSE: pannello HUD trascinato da ", stato_prima, " a ", hud.position)
		main.ui.ripristina_posizioni()
		quit(0)
	return false
