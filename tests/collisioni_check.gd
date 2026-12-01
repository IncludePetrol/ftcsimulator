extends SceneTree
## Collaudo delle collisioni delle palline: pavimento, pareti, FLOWER, robot che le schiaccia.
## Misura: palline scappate (fuori campo / sotto il pavimento / in volo), compenetrazioni,
## e palline che "tremano" sul posto (si muovono ma non vanno da nessuna parte).
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://tests/collisioni_check.gd

var main: Node
var par: Node
var t := 0.0
var stato := {}
var risultati := []
var coda: Array[Callable] = []
var _corrente: Callable


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	par = root.get_node("Parametri")
	coda = [_test_pavimento, _test_muro_spinta, _test_muro_tiri, _test_fiori_dentro, _test_fiori_spinta, _test_fiori_tiri]


func _inp(lx := 0.0, ly := 0.0, rx := 0.0, lt := 0.0, rt := 0.0) -> Dictionary:
	return {"left_x": lx, "left_y": ly, "right_x": rx, "lt": lt, "rt": rt, "a": false, "b": false, "lancia": false, "espelli": false}


func _reset() -> void:
	par.sfida = "percorso"
	main.ricomincia()
	main.campo.pulisci_elementi()
	for c in main.sfide.coni:
		if is_instance_valid(c):
			c.queue_free()
	main.sfide.coni.clear()
	stato = {"scappate": {}, "pen_pav": 0.0, "pen_muro": 0.0, "pos": {}, "vmax": {}, "salti": 0}


func _metti_robot(pos: Vector3, yaw: float) -> void:
	var r: Robot = main.robot
	pos.y = main.campo.tile_top + 0.002
	r.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	r.linear_velocity = Vector3.ZERO
	r.angular_velocity = Vector3.ZERO
	r.reset_physics_interpolation()


func _palle() -> Array:
	return main.campo.elementi.filter(func(e): return is_instance_valid(e) and not e.freeze)


func _raggio(e: Node) -> float:
	return (Campo.NECTAR_D if e.is_in_group("nectar") else Campo.POLLEN_D) / 2.0


## Controlli ad ogni passo
func _misura(t_quiete: float) -> void:
	var tt: float = main.campo.tile_top
	for e in _palle():
		var p: Vector3 = e.global_position
		var r := _raggio(e)
		if maxf(absf(p.x), absf(p.z)) < Campo.HALF:   # fuori campo c'e' il pavimento della palestra
			stato["pen_pav"] = maxf(stato["pen_pav"], tt + r - p.y if p.y < tt + 0.2 else 0.0)
		if maxf(absf(p.x), absf(p.z)) < Campo.HALF + 0.05 and p.y < 0.3:
			stato["pen_muro"] = maxf(stato["pen_muro"], maxf(absf(p.x), absf(p.z)) + r - Campo.HALF)
		# scappata = attraverso la parete (sotto la sua cima) o sotto il pavimento
		var fuori := maxf(absf(p.x), absf(p.z)) > Campo.HALF + 0.005
		if fuori and not stato.has("visto_%d" % e.get_instance_id()):
			# prima volta oltre la parete: e' passata SOPRA (ok) o ATTRAVERSO?
			stato["visto_%d" % e.get_instance_id()] = true
			if p.y < 0.33:
				stato["scappate"][e.get_instance_id()] = true
				print("   attraverso la parete: pos ", p, " vel ", e.linear_velocity)
		if p.y < tt - 0.005:
			stato["scappate"][e.get_instance_id()] = true
		# salto di velocita' enorme in un passo (= "teletrasporto" della risoluzione dei contatti)
		var v: Vector3 = e.linear_velocity
		var id: int = e.get_instance_id()
		# guadagno di velocita' impossibile in un passo (il robot va al massimo a 1,6 m/s)
		if stato["vmax"].has(id) and v.length() - stato["vmax"][id].length() > 3.5:
			stato["salti"] += 1
		stato["vmax"][id] = v
		if t >= t_quiete and not stato["pos"].has(id):
			stato["pos"][id] = [p, 0.0]
		if t >= t_quiete:
			stato["pos"][id][1] = maxf(stato["pos"][id][1], v.length())


func _riepilogo(nome: String) -> void:
	var tremano := 0
	for e in _palle():
		var id: int = e.get_instance_id()
		if stato["pos"].has(id):
			var spost: float = (e.global_position - stato["pos"][id][0]).length()
			if stato["pos"][id][1] > 0.03 and spost < 0.02:
				tremano += 1
				var rp: Vector3 = main.robot.global_position
				print("   trema: %s  pos %s  v_max %.2f  dist robot %.2f  sleeping %s  contatti %d" % [
					e.get_groups()[0], e.global_position, stato["pos"][id][1], (e.global_position - rp).length(), e.sleeping, e.get_contact_count()])
	risultati.append("%-28s palline %2d  scappate %d  tremano %d  salti di velocita' %d  compenetrazione pavimento %.1f mm  muro %.1f mm" % [
		nome, _palle().size(), stato["scappate"].size(), tremano, stato["salti"],
		maxf(0.0, stato["pen_pav"]) * 1000.0, maxf(0.0, stato["pen_muro"]) * 1000.0])


# --- 1. pavimento: pioggia di palline e robot che ci passa sopra
func _test_pavimento(dt: float) -> bool:
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(-1.2, 0, 1.4), 0.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 40:
			var b: RigidBody3D = main.campo.crea_pollen(Vector3(rng.randf_range(-1.2, -0.7), 0.1 + i * 0.03, rng.randf_range(-1.0, 1.2)))
			b.linear_velocity = Vector3(rng.randf_range(-1, 1), -3.0, rng.randf_range(-1, 1))
		for i in 4:
			main.campo.crea_nectar(Vector3(-0.95, 0.2, -0.6 + i * 0.4), "rosso")
	# robot FAST avanti in mezzo alle palline per 3 s, poi fermo
	main.input_override = _inp(0, -1, 0, 0, 1) if t < 3.0 else _inp()
	_misura(5.0)
	if t > 6.5:
		_riepilogo("PAVIMENTO + robot sopra")
		return true
	return false


# --- 2. robot che spinge una fila di palline contro la parete
func _test_muro_spinta(dt: float) -> bool:
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(0.9, 0, -0.6), 0.0)
		for i in 6:
			main.campo.crea_pollen(Vector3(0.75 + i * 0.06, main.campo.tile_top + 0.036, -1.3))
			main.campo.crea_pollen(Vector3(0.75 + i * 0.06, main.campo.tile_top + 0.036, -Campo.HALF + 0.04))
		main.campo.crea_nectar(Vector3(1.1, main.campo.tile_top + 0.046, -1.5), "blu")
	main.input_override = _inp(0, -1, 0, 0, 1) if t < 3.5 else _inp()
	_misura(4.5)
	if t > 6.0:
		_riepilogo("MURO robot che schiaccia")
		return true
	return false


# --- 3. tiri veloci contro le pareti e negli angoli
func _test_muro_tiri(dt: float) -> bool:
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(0, 0, 0.0), 0.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 30:
			var a := rng.randf_range(0, TAU)
			var b: RigidBody3D = main.campo.crea_pollen(Vector3(cos(a) * 1.2, 0.1 + rng.randf() * 0.4, sin(a) * 1.2))
			b.linear_velocity = Vector3(cos(a), rng.randf_range(-0.3, 0.5), sin(a)) * rng.randf_range(4.0, 9.0)
	main.input_override = _inp()
	_misura(5.0)
	if t > 6.5:
		_riepilogo("MURO tiri a 4-9 m/s")
		return true
	return false


# --- 4. palline fatte cadere dentro i FLOWER
func _test_fiori_dentro(dt: float) -> bool:
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(0, 0, 0.0), 0.0)
		for g in main.campo.info["fiori"]:
			var b: Dictionary = main.campo.info["fiori"][g]
			var c := (Vector3(b["min"][0], 0, b["min"][2]) + Vector3(b["max"][0], 0, b["max"][2])) / 2.0
			main.campo.crea_nectar(c + Vector3(0, 0.75, 0), "rosso")
			main.campo.crea_pollen(c + Vector3(0.01, 0.9, 0))
			main.campo.crea_pollen(c + Vector3(-0.01, 1.0, 0.005))
	main.input_override = _inp()
	_misura(3.5)
	if t > 5.5:
		var dentro := 0
		for e in _palle():
			for g in main.campo.info["fiori"]:
				var b: Dictionary = main.campo.info["fiori"][g]
				var p: Vector3 = e.global_position
				if p.x > b["min"][0] - 0.02 and p.x < b["max"][0] + 0.02 and p.z > b["min"][2] - 0.02 and p.z < b["max"][2] + 0.02:
					dentro += 1
		_riepilogo("FLOWER palline dentro")
		risultati[-1] += "  (rimaste nel tubo %d/12)" % dentro
		return true
	return false


# --- 5. robot che spinge palline contro un FLOWER
func _test_fiori_spinta(dt: float) -> bool:
	if t == 0.0:
		_reset()
		# FLOWER_ON a x -0.59, z -1.75 (contro la parete nord)
		_metti_robot(Vector3(-0.59, 0, -0.9), 0.0)
		for i in 5:
			main.campo.crea_pollen(Vector3(-0.71 + i * 0.06, main.campo.tile_top + 0.036, -1.55))
	main.input_override = _inp(0, -1, 0, 0, 1) if t < 3.0 else _inp()
	_misura(4.0)
	if t > 5.5:
		_riepilogo("FLOWER robot che schiaccia")
		return true
	return false


# --- 6. tiri contro i FLOWER
func _test_fiori_tiri(dt: float) -> bool:
	if t == 0.0:
		_reset()
		_metti_robot(Vector3(0, 0, 0.6), 0.0)
		var k := 0
		for g in main.campo.info["fiori"]:
			var b: Dictionary = main.campo.info["fiori"][g]
			var c := (Vector3(b["min"][0], 0.3, b["min"][2]) + Vector3(b["max"][0], 0.3, b["max"][2])) / 2.0
			for j in 5:
				var dir := -c
				dir.y = 0
				dir = dir.normalized()
				var lat := dir.cross(Vector3.UP) * (j - 2) * 0.04
				var p := c + dir * 0.6 + lat + Vector3(0, 0.06 * (j % 3) - 0.15, 0)
				var bb: RigidBody3D = main.campo.crea_pollen(p)
				bb.linear_velocity = -dir * (5.0 + k % 4)
				k += 1
	main.input_override = _inp()
	_misura(4.0)
	if t > 5.5:
		_riepilogo("FLOWER tiri a 5-8 m/s")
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
