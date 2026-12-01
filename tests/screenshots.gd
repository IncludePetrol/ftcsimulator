extends SceneTree
## Salva screenshot in res://screenshots/ (serve una finestra, non headless):
##   Godot_v4.6.2-stable_win64.exe --path . -s res://tests/screenshots.gd
var main: Node
var n := 0
var passi := []
var i := 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var par = root.get_node("Parametri")
	par.sfida = "libera"
	passi = [
		["vista", "pilota"], ["shot", "vista_pilota"],
		["vista", "dietro"], ["shot", "vista_dietro"],
		["vista", "alto"], ["shot", "vista_alto"],
		["vista", "libera"], ["shot", "vista_libera"],
		["vicino", ""], ["shot", "robot_vicino"],
		["sfida", "percorso"], ["vista", "alto"], ["shot", "sfida_percorso"],
		["sfida", "partita"], ["vista", "libera"], ["shot", "sfida_partita"],
		["mirino", ""], ["laterale", ""], ["shot", "mirino_lanciatore"],
		["nascondi", ""], ["vista", "pilota"], ["shot", "pannelli_nascosti"], ["nascondi", ""],
		["menu", ""], ["shot", "menu"],
	]


func _process(_dt: float) -> bool:
	n += 1
	if n == 30:
		main.input_override = {"left_x": 0.0, "left_y": -0.6, "right_x": 0.0, "lt": 0.0, "rt": 0.0, "a": true, "b": false}
	if n == 140:
		main.input_override = {"left_x": 0.0, "left_y": 0.0, "right_x": 0.0, "lt": 0.0, "rt": 0.0, "a": false, "b": false}
	if n >= 200 and (n - 200) % 30 == 0:
		if i >= passi.size():
			quit(0)
			return false
		var p: Array = passi[i]
		match p[0]:
			"vista":
				main.cam.vista = p[1]
				main.cam._inizializzata = false
			"vicino":
				main.cam.vista = "libera"
				main.cam._orbit_target = main.robot.global_position + Vector3(0, 0.12, 0)
				main.cam._orbit_dist = 0.9
				main.cam._orbit_yaw = 2.3
				main.cam._orbit_pitch = 0.45
				main.cam._inizializzata = true
			"sfida":
				root.get_node("Parametri").sfida = p[1]
				main.ricomincia()
			"mirino":
				root.get_node("Parametri").mirino = true
				root.get_node("Parametri").sfida = "libera"
				main.ricomincia()
				var h = main.campo.hives["rossa"]
				var c: Vector3 = h.nodo.global_transform * h.celle[h.cella_su_locale()].get_center()
				main.robot.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, main.campo.tile_top, c.z + 1.2))
				main.robot.reset_physics_interpolation()
			"laterale":
				main.cam.vista = "libera"
				main.cam._orbit_target = main.robot.global_position + Vector3(0, 0.7, -0.5)
				main.cam._orbit_dist = 2.6
				main.cam._orbit_yaw = -PI / 2
				main.cam._orbit_pitch = 0.15
				main.cam._inizializzata = true
			"nascondi":
				root.get_node("Parametri").mirino = false
				main.ui.commuta_tutti()
			"menu":
				paused = false
				main.ui.apri_menu("libera")
			"shot":
				var img := root.get_viewport().get_texture().get_image()
				img.save_png("res://screenshots/%s.png" % p[1])
		i += 1
	return false
