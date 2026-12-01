extends SceneTree
## Collaudo del tutorial: simula i comandi di ogni passo e controlla che si completi.
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://tests/tutorial_check.gd
var main: Node
var t := 0.0
var t_passo := 0.0
var passo := -1
var esiti := []


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _inp(lx := 0.0, ly := 0.0, rx := 0.0, lt := 0.0, rt := 0.0) -> Dictionary:
	return {"left_x": lx, "left_y": ly, "right_x": rx, "lt": lt, "rt": rt, "a": false, "b": false, "lancia": false, "espelli": false}


func _metti(pos: Vector3, yaw: float) -> void:
	var r: Robot = main.robot
	r.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, main.campo.tile_top + 0.002, pos.z))
	r.linear_velocity = Vector3.ZERO
	r.angular_velocity = Vector3.ZERO
	r.reset_physics_interpolation()
	main.logica.reset()


func _physics_process(dt: float) -> bool:
	t += dt
	if t < 1.0:
		return false
	var tut = main.tutorial
	if passo == -1:
		main._avvia_tutorial()
		print("palline sul campo all'inizio del tutorial: ", main.campo.elementi.size())
		passo = 0
		t_passo = 0.0
	if not tut.attivo:
		for e in esiti:
			print(e)
		quit(0)
		return false
	if tut._i != passo:
		esiti.append("passo %2d %-22s %s in %.1f s" % [passo + 1, tut._passi[passo]["t"], "OK", t_passo])
		passo = tut._i
		t_passo = 0.0
		# ogni passo parte dal centro del campo, rivolto verso il lato blu
		if passo in [1, 4, 5]:
			_metti(Vector3(0.9, 0, 0.9), 0.0)
	t_passo += dt
	if t_passo > 25.0:
		esiti.append("passo %2d %-22s NON COMPLETATO (stato: %s)" % [passo + 1, tut._passi[passo]["t"], tut._stato.text])
		tut.avanti()
		return false
	var p: Dictionary = tut._passi[passo]
	var i := _inp()
	match passo:
		0, 10:
			if t_passo > 0.5:
				tut.avanti()
		1:
			i = _inp(0, -1)
		2:
			i = _inp(1, -1)
		3:
			i = _inp(0, 0, 1)
		4:
			i = _inp(0, -1, 0, 1)
		5:
			i = _inp(0, -1, 0, 0, 1)
		6:
			i["a"] = t_passo < 0.05
			i["left_y"] = -0.5
		7:
			i["gecko"] = true
		8:
			if not main.robot.volano_on and t_passo < 0.5 and not has_meta("volano"):
				set_meta("volano", true)
				main.sistema_override = {"volano": true}   # come premere F una volta
			i["lancia"] = t_passo > 1.5
		9:
			if t_passo < 0.05:
				var h: Hive = main.campo.hives[root.get_node("Parametri").alleanza]
				var c: Vector3 = h.nodo.global_transform * h.celle[h.cella_su_locale()].get_center()
				_metti(Vector3(c.x, 0, c.z + (1.1 if root.get_node("Parametri").alleanza == "rossa" else -1.1)), PI if root.get_node("Parametri").alleanza == "rossa" else 0.0)
				main.robot.volano_on = true
			i["lancia"] = fmod(t_passo, 1.0) < 0.05 and t_passo > 1.0
	main.input_override = i
	return false
