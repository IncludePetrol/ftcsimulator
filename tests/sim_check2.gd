extends SceneTree
## Collaudo: urti realistici, catena, ribaltamento HIVE, lancio.
##   godot --headless --path . -s res://tests/sim_check2.gd

var main: Node
var par: Node
var t := 0.0
var passo := 0
var stato := {}
var risultati := []
var coda: Array[Callable] = []
var _corrente: Callable
var _durata := 0.0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	par = root.get_node("Parametri")
	coda = [
		_test_urto.bind("parete angolata 25 gradi", Vector3(-0.6, 0, -0.6), deg_to_rad(25.0)),
		_test_urto.bind("FLOWER preso fuori asse", Vector3(-0.38, 0, -1.0), 0.0),
		_test_urto.bind("parete frontale centrata", Vector3(1.0, 0, -1.0), 0.0),
		_test_catena.bind(2.0, true), _test_catena.bind(0.6, true), _test_catena.bind(0.4, true), _test_catena.bind(2.0, false),
		_test_hive.bind(7, 0), _test_hive.bind(8, 0), _test_hive.bind(2, 3), _test_hive.bind(3, 3),
	]
	coda.append(_test_lancio.bind(71.0, 5.8))
	coda.append(_test_dopo_tip)
	coda.append(_test_pavimento)
	coda.append(_test_espelli_muro)


func _inp(lx := 0.0, ly := 0.0, rx := 0.0, lt := 0.0, rt := 0.0) -> Dictionary:
	return {"left_x": lx, "left_y": ly, "right_x": rx, "lt": lt, "rt": rt, "a": false, "b": false, "lancia": false, "espelli": false}


func _reset(sfida := "percorso") -> void:
	par.sfida = sfida
	par.valori["ACCEL_TIME"] = 2.0
	par.valori["RAMPA_ATTIVA"] = true
	main._applica_parametri()
	main.ricomincia()
	main.campo.pulisci_elementi()
	for c in main.sfide.coni:
		if is_instance_valid(c):
			c.queue_free()
	main.sfide.coni.clear()


func _metti_robot(pos: Vector3, yaw: float) -> void:
	var r: Robot = main.robot
	pos.y = main.campo.tile_top + 0.002
	r.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	r.linear_velocity = Vector3.ZERO
	r.angular_velocity = Vector3.ZERO
	r.reset_physics_interpolation()


# ----------------------------------------------------------------- urti
func _test_urto(dt: float, nome: String, pos: Vector3, yaw: float) -> bool:
	var r: Robot = main.robot
	if t == 0.0:
		_reset()
		_metti_robot(pos, yaw)   # yaw 0 = avanti verso -Z (parete nord)
		stato = {"vmax": 0.0, "wmax": 0.0, "yaw0": yaw, "urto": -1.0, "vmin_dopo": 99.0}
	main.input_override = _inp(0, -1, 0, 0, 1.0)   # FAST tutto avanti
	var v := r.velocita_avanti()
	if stato["urto"] < 0.0:
		stato["vmax"] = maxf(stato["vmax"], v)
		if t > 0.5 and v < stato["vmax"] - 0.25:
			stato["urto"] = t
			stato["v_impatto"] = stato["vmax"]
			stato["yaw_impatto"] = r.global_rotation.y
	else:
		stato["wmax"] = maxf(stato["wmax"], absf(r.angular_velocity.y))
		stato["vmin_dopo"] = minf(stato["vmin_dopo"], v)
		if t - stato["urto"] > 0.6:
			var dyaw := rad_to_deg(wrapf(r.global_rotation.y - stato["yaw_impatto"], -PI, PI))
			risultati.append("URTO %-26s v_impatto %.2f m/s  rimbalzo %.2f m/s  w_max %.2f rad/s  rotazione dopo 0,6 s %+.1f gradi  urti %d  catena %s" % [
				nome, stato["v_impatto"], stato["vmin_dopo"], stato["wmax"], dyaw, r.bumps, str(r.chain_ok)])
			return true
	if t > 6.0:
		risultati.append("URTO %s: nessun urto rilevato" % nome)
		return true
	return false


# ----------------------------------------------------------------- catena
func _test_catena(dt: float, accel: float, rampa: bool) -> bool:
	var r: Robot = main.robot
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(-1.2, 0, 1.2), PI / 2)
		par.valori["ACCEL_TIME"] = accel
		par.valori["RAMPA_ATTIVA"] = rampa
		main._applica_parametri()
	main.input_override = _inp(0, -1, 0, 0, 1.0)
	if t > 1.2:
		risultati.append("CATENA ACCEL_TIME %.1f s rampa %s -> catena %s" % [accel, "si" if rampa else "NO", "intatta" if r.chain_ok == [true, true] else "ROTTA " + str(r.chain_ok)])
		par.valori["ACCEL_TIME"] = 2.0
		par.valori["RAMPA_ATTIVA"] = true
		main._applica_parametri()
		return true
	return false


# ----------------------------------------------------------------- HIVE
func _test_hive(dt: float, n_pollen: int, n_nectar: int) -> bool:
	var h: Hive = main.campo.hives["rossa"]
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(-1.5, 0, 1.5), 0.0)
		stato = {"messi": 0, "tip": 0}
		var cb := func(_c): stato["tip"] += 1
		stato["cb"] = cb
		h.ribaltata.connect(cb)
	main.input_override = _inp()
	var box: AABB = h.celle[h.cella_su_locale()]
	var sopra: Vector3 = h.nodo.global_transform * (box.get_center() + Vector3(0, 0.08, 0))
	var totale := n_pollen + n_nectar
	if stato["messi"] < totale and t > 0.3 + stato["messi"] * 0.6:
		# appoggiate piano, come nella prova ufficiale ("8th Pollen is Gently Placed")
		var k: int = stato["messi"]
		var off := Vector3(-0.15 + (k % 4) * 0.1, 0.05 * (k / 4), 0.0)
		if stato["messi"] < n_nectar:
			main.campo.crea_nectar(sopra + off, "rosso")
		else:
			main.campo.crea_pollen(sopra + off)
		stato["messi"] += 1
	if t > 0.3 + totale * 0.6 + 2.5:
		risultati.append("HIVE %d POLLEN + %d NECTAR -> carico %.2f  %s" % [n_pollen, n_nectar, h.carico_su if stato["tip"] == 0 else -1.0,
				"SI RIBALTA (TIP)" if stato["tip"] > 0 else "non si ribalta"])
		h.ribaltata.disconnect(stato["cb"])
		return true
	return false


# ----------------------------------------------------------------- lancio
func _test_lancio(dt: float, ang: float, vel: float) -> bool:
	var r: Robot = main.robot
	var h: Hive = main.campo.hives["rossa"]
	if t == 0.0:
		_reset()
		par.valori["LANCIO_ANGOLO"] = ang
		par.valori["LANCIO_VELOCITA"] = vel
		main._applica_parametri()
		# davanti alla HIVE rossa, sul lato dell'alleanza, rivolto verso la cella in alto
		var su_c: Vector3 = h.nodo.global_transform * h.celle[h.cella_su_locale()].get_center()
		_metti_robot(Vector3(su_c.x, 0, su_c.z + 1.1), PI)   # retro verso il lato aperto della CELL
		r.pollen_dentro = 3
		r.volano_on = true
		stato = {"dentro_max": 0}
	var lancia := t > 1.5 and t < 2.6
	main.input_override = _inp()
	main.input_override["lancia"] = lancia
	stato["dentro_max"] = maxi(stato["dentro_max"], h.elementi_in_cella_su(main.campo.elementi).size())
	if t > 4.5:
		risultati.append("LANCIO angolo %.0f vel %.1f -> POLLEN nella CELL: %d / 3" % [ang, vel, h.elementi_in_cella_su(main.campo.elementi).size()])
		r.volano_on = false
		return true
	return false


# ----------------------------------------------------------------- HIVE dopo il TIP
## 8 POLLEN -> TIP; le palline devono CADERE dalla cella che si gira; poi si tira dall'altro
## lato nella nuova cella in alto e le palline devono restarci (niente attraversamenti).
func _test_dopo_tip(dt: float) -> bool:
	var h: Hive = main.campo.hives["rossa"]
	var r: Robot = main.robot
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(-1.5, 0, 1.5), 0.0)
		stato = {"messi": 0, "fase": 0, "tip": 0}
		var cb := func(_c): stato["tip"] += 1
		stato["cb"] = cb
		h.ribaltata.connect(cb)
		stato["vecchia"] = h.cella_su_locale()
	main.input_override = _inp()
	if stato["fase"] == 0:
		var box: AABB = h.celle[stato["vecchia"]]
		var sopra: Vector3 = h.nodo.global_transform * (box.get_center() + Vector3(0, 0.08, 0))
		if stato["messi"] < 8 and t > 0.3 + stato["messi"] * 0.6:
			var k: int = stato["messi"]
			main.campo.crea_pollen(sopra + Vector3(-0.15 + (k % 4) * 0.1, 0.05 * (k / 4), 0.0))
			stato["messi"] += 1
		if stato["tip"] > 0:
			stato["fase"] = 1
			stato["t1"] = t
	elif stato["fase"] == 1 and t - stato["t1"] > 3.0:
		# quante sono rimaste nella cella che ora e' in basso?
		var inv := h.nodo.global_transform.affine_inverse()
		var rimaste := 0
		var a_terra := 0
		for e in main.campo.elementi:
			if is_instance_valid(e) and e.is_in_group("pollen"):
				if h.celle[stato["vecchia"]].has_point(inv * e.global_position):
					rimaste += 1
				elif e.global_position.y < 0.2:
					a_terra += 1
		risultati.append("HIVE dopo TIP: POLLEN rimaste nella cella girata %d, cadute a terra %d (su 8)" % [rimaste, a_terra])
		# tiro dall'altro lato nella nuova cella in alto
		var su_c: Vector3 = h.nodo.global_transform * h.celle[h.cella_su_locale()].get_center()
		var lato := signf(su_c.z - h.nodo.global_position.z)
		_metti_robot(Vector3(su_c.x, 0, su_c.z + lato * 1.1), 0.0 if lato > 0 else PI)
		r.global_transform.basis = Basis(Vector3.UP, PI if lato > 0 else 0.0)
		r.pollen_dentro = 3
		r.volano_on = true
		stato["fase"] = 2
		stato["t2"] = t
	elif stato["fase"] == 2:
		main.input_override["lancia"] = t - stato["t2"] > 1.5 and t - stato["t2"] < 2.6
		if t - stato["t2"] > 5.0:
			risultati.append("HIVE dopo TIP: tiro nella nuova cella in alto (altro lato) -> %d / 3 dentro" % h.elementi_in_cella_su(main.campo.elementi).size())
			h.ribaltata.disconnect(stato["cb"])
			r.volano_on = false
			return true
	return t > 30.0


# ----------------------------------------------------------------- palline e pavimento
func _test_pavimento(dt: float) -> bool:
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(-1.5, 0, 1.5), 0.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i in 25:
			var b: RigidBody3D = main.campo.crea_pollen(Vector3(rng.randf_range(-1, 1), 0.3 + i * 0.02, rng.randf_range(-1, 0.5)))
			b.linear_velocity = Vector3(rng.randf_range(-1, 1), -2.0, rng.randf_range(-1, 1))
		stato = {"pen": 0.0}
	main.input_override = _inp()
	if t > 0.5:
		for e in main.campo.elementi:
			if is_instance_valid(e) and e.is_in_group("pollen"):
				var pen: float = (main.campo.tile_top + Campo.POLLEN_D / 2.0) - e.global_position.y
				stato["pen"] = maxf(stato["pen"], pen)
	if t > 3.0:
		risultati.append("PAVIMENTO: compenetrazione massima POLLEN/piastrelle %.1f mm" % (stato["pen"] * 1000.0))
		return true
	return false


# ----------------------------------------------------------------- espulsione contro il muro
func _test_espelli_muro(dt: float) -> bool:
	var r: Robot = main.robot
	if t == 0.0:
		_reset()
		# muso del robot appoggiato alla parete nord (z = -HALF)
		_metti_robot(Vector3(0.9, 0, -Campo.HALF + 0.265), 0.0)
		r.pollen_dentro = 4
		stato = {"pen": 0.0}
	main.input_override = _inp(0, -0.3)   # spinge piano contro il muro
	main.input_override["espelli"] = t > 0.5
	for e in main.campo.elementi:
		if is_instance_valid(e) and e.is_in_group("pollen"):
			var p: Vector3 = e.global_position
			var dentro_muro := maxf(absf(p.x), absf(p.z)) + Campo.POLLEN_D / 2.0 - Campo.HALF
			stato["pen"] = maxf(stato["pen"], dentro_muro)
	if t > 3.0:
		var fuori := 0
		for e in main.campo.elementi:
			if is_instance_valid(e) and e.is_in_group("pollen"):
				fuori += 1
		risultati.append("ESPELLI CONTRO IL MURO: espulse %d, rimaste nel robot %d, compenetrazione max nel muro %.1f mm, robot fermo %s" % [
			fuori, r.pollen_dentro, maxf(0.0, stato["pen"]) * 1000.0, str(r.linear_velocity.length() < 0.2)])
		return true
	return false


# ----------------------------------------------------------------- mouse sul menu
func _test_mouse(dt: float) -> bool:
	if t == 0.0:
		_reset()
		main.get_tree().paused = true
		main.ui.apri_menu("libera")
		stato = {"fase": 0}
		return false
	main.input_override = _inp()
	if stato["fase"] == 0 and t > 0.3:
		# clic vero sul pulsante "Riprendi"
		var b: Button = null
		for c in main.ui.menu.find_children("*", "Button", true, false):
			if (c as Button).text.strip_edges().to_lower() == "riprendi":
				b = c
		var centro: Vector2 = b.get_global_rect().get_center()
		for premuto in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = premuto
			ev.position = centro
			ev.global_position = centro
			root.push_input(ev)
		stato["fase"] = 1
		stato["t1"] = t
	elif stato["fase"] == 1 and t - stato["t1"] > 0.2:
		risultati.append("MOUSE: clic su Riprendi -> menu %s" % ("CHIUSO (ok)" if not main.ui.menu_aperto else "ancora aperto (NON funziona)"))
		main.get_tree().paused = false
		return true
	return false


func _physics_process(dt: float) -> bool:
	if _corrente.is_null():
		if coda.is_empty():
			for x in risultati:
				print(x)
			quit(0)
			return false
		_corrente = coda.pop_front()
		t = 0.0
	if _corrente.call(dt):
		_corrente = Callable()
		t = 0.0
		return false
	t += dt
	return false
