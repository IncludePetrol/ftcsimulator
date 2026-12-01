extends SceneTree
## Foto per il README (grafica Alta, 1920x1080) in res://docs/img/
##   Godot_v4.6.2-stable_win64.exe --path . -s res://tests/foto_readme.gd
var main: Node
var par: Node
var t := 0.0
var passi := []
var i := 0
var attesa := 0.0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	par = root.get_node("Parametri")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	passi = [
		[_prepara_campo, 2.0], [_orbita.bind(Vector3(0, 0.4, 0.2), 5.2, 0.9, 0.5), 0.6], [_pannelli.bind(false), 0.3], [_foto.bind("copertina"), 0.2],
		[_pannelli.bind(true), 0.3], [_vista.bind("pilota"), 0.8], [_foto.bind("vista_pilota"), 0.2],
		[_pannelli.bind(false), 0.2], [_robot_vicino, 0.8], [_foto.bind("robot"), 0.2],
		[_hive_piena, 3.0], [_foto.bind("hive_trasparente"), 0.2],
		[_lancio, 0.05], [_aspetta_volo, 0.32], [_foto.bind("lancio"), 0.2],
		[_percorso, 1.5], [_foto.bind("vista_alto_percorso"), 0.2],
		[_partita, 2.0], [_foto.bind("partita"), 0.2],
		[_menu, 0.6], [_foto.bind("menu"), 0.2],
		[_titolo, 1.5], [_foto.bind("titolo"), 0.2],
		[_tutorial, 1.2], [_foto.bind("tutorial"), 0.2],
	]


func _pannelli(v: bool) -> void:
	for k in par.pannelli:
		par.pannelli[k] = v
	main.ui.applica_pannelli()


func _vista(v: String) -> void:
	main.cam.vista = v
	main.cam._inizializzata = false


func _orbita(target: Vector3, dist: float, yaw: float, pitch: float) -> void:
	main.cam.vista = "libera"
	main.cam._orbit_target = target
	main.cam._orbit_dist = dist
	main.cam._orbit_yaw = yaw
	main.cam._orbit_pitch = pitch
	main.cam._inizializzata = true


func _prepara_campo() -> void:
	par.sfida = "libera"
	par.alleanza = "rossa"
	main._qualita(3)
	main.ricomincia()
	main.ui.nascondi_messaggio()
	main.ui.mostra_avviso("", 0.0)
	main.robot.global_transform = Transform3D(Basis(Vector3.UP, -0.6), Vector3(-0.95, main.campo.tile_top, 0.85))
	main.robot.reset_physics_interpolation()


func _robot_vicino() -> void:
	var r: Robot = main.robot
	_orbita(r.global_position + Vector3(0, 0.13, 0), 0.95, r.global_rotation.y + 2.4, 0.42)


func _hive_piena() -> void:
	var h: Hive = main.campo.hives["rossa"]
	var box: AABB = h.celle[h.cella_su_locale()]
	var c: Vector3 = h.nodo.global_transform * box.get_center()
	for k in 5:
		main.campo.crea_pollen(c + Vector3(-0.16 + k * 0.08, 0.12, 0.0))
	_orbita(c + Vector3(0, -0.05, 0), 1.25, 0.15, 0.32)


func _lancio() -> void:
	var r: Robot = main.robot
	var h: Hive = main.campo.hives["rossa"]
	var c: Vector3 = h.nodo.global_transform * h.celle[h.cella_su_locale()].get_center()
	r.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, main.campo.tile_top, c.z + 1.1))
	r.reset_physics_interpolation()
	r.pollen_dentro = 3
	r.volano = 1.0
	r.volano_on = true
	par.mirino = true
	_orbita(Vector3(c.x, 0.8, c.z + 0.6), 2.4, -PI / 2 + 0.25, 0.12)
	main.input_override = {"left_x": 0.0, "left_y": 0.0, "right_x": 0.0, "lt": 0.0, "rt": 0.0, "a": false, "b": false, "lancia": true, "espelli": false}


func _aspetta_volo() -> void:
	main.input_override = {}


func _percorso() -> void:
	par.mirino = false
	par.sfida = "percorso"
	main.ricomincia()
	main.ui.nascondi_messaggio()
	_vista("alto")
	_pannelli(false)


func _partita() -> void:
	par.sfida = "partita"
	main.ricomincia()
	main.ui.nascondi_messaggio()
	_pannelli(true)
	_vista("pilota")


func _menu() -> void:
	main.get_tree().paused = true
	main.ui.apri_menu("partita")


func _titolo() -> void:
	main.ui.chiudi_menu()
	main.get_tree().paused = false
	par.sfida = "partita"
	main.ricomincia()
	main.ui.nascondi_messaggio()
	main._apri_titolo()
	main.cam._orbit_yaw = 0.9


func _tutorial() -> void:
	main._avvia_tutorial()
	main.ui.nascondi_messaggio()
	for k in 6:
		main.tutorial.avanti()


func _foto(nome: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/img"))
	img.save_jpg("res://docs/img/%s.jpg" % nome, 0.86)
	print("foto ", nome)


func _process(dt: float) -> bool:
	t += dt
	if t < 2.0:
		return false
	attesa -= dt
	if attesa > 0.0:
		return false
	if i >= passi.size():
		main.tutorial.ferma()
		_pannelli(true)
		par.mirino = false
		par.salva()
		quit(0)
		return false
	var p: Array = passi[i]
	(p[0] as Callable).call()
	attesa = p[1]
	i += 1
	return false
