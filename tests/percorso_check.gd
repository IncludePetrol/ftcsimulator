extends SceneTree
## Percorso: dopo le 4 porte, robot fermo e solo in parte nel riquadro giallo -> "Parcheggiato!"
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://tests/percorso_check.gd
var main: Node
var t := 0.0
var msg := ""
var _salvata := ""   # classifica locale vera: la rimetto a posto alla fine
func _initialize() -> void:
	_salvata = FileAccess.get_file_as_string("user://classifica.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _physics_process(dt: float) -> bool:
	t += dt
	var s = main.sfide
	if absf(t - 1.0) < dt / 2.0:
		root.get_node("Parametri").sfida = "percorso"
		main.ricomincia()
		s.messaggio.connect(func(a, _b, _c): msg = a)
		s.in_corso = true
		s.porta_succ = s._porte_mondo.size()
		var c: Vector2 = s._flip(s.PARCHEGGIO.get_center())
		# centro del robot fuori dal riquadro: dentro solo il muso
		var r: Robot = main.robot
		r.global_transform = Transform3D(Basis.IDENTITY, Vector3(c.x, main.campo.tile_top + 0.002, c.y + s.PARCHEGGIO.size.y / 2.0 + 0.15))
		r.linear_velocity = Vector3.ZERO
		r.reset_physics_interpolation()
	main.input_override = {"left_x": 0.0, "left_y": 0.0, "right_x": 0.0, "lt": 0.0, "rt": 0.0, "a": false, "b": false, "lancia": false, "espelli": false}
	if t > 3.0:
		print("PERCORSO parcheggio parziale e fermo -> ", "OK: " + msg if s.finita else "NON riconosciuto")
		var f := FileAccess.open("user://classifica.cfg", FileAccess.WRITE)
		f.store_string(_salvata)
		f.close()
		quit(0)
	return false
