extends SceneTree
## Collaudo della fisica sulla scena vera (headless):
##   godot --headless --path . -s res://tests/sim_check.gd
## Misura velocita', rotazione, assetto, stress catena e raccolta POLLEN.

var main: Node
var t := 0.0
var fase := 0
var log := []
var dati := {}


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _inp(lx := 0.0, ly := 0.0, rx := 0.0, lt := 0.0, rt := 0.0, a := false, b := false) -> Dictionary:
	return {"left_x": lx, "left_y": ly, "right_x": rx, "lt": lt, "rt": rt, "a": a, "b": b}


func _physics_process(dt: float) -> bool:
	t += dt
	var r: Robot = main.robot
	match fase:
		0:   # assestamento sul foam
			main.input_override = _inp()
			if t > 1.0:
				dati["y_riposo"] = r.global_position.y
				dati["carichi"] = r.wheel_load.duplicate()
				dati["pos0"] = r.global_position
				_next()
		1:   # tutto avanti in NORMAL per 2,5 s
			main.input_override = _inp(0, -1)
			if absf(t - 1.0) < dt / 2:
				dati["v_1s"] = r.velocita_avanti()
				dati["speed_1s"] = main.logica.speed
			if t > 2.5:
				dati["v_normal"] = r.velocita_avanti()
				dati["catena_dopo_normal"] = r.chain_ok.duplicate()
				dati["dist_2_5s"] = (r.global_position - dati["pos0"]).length()
				dati["pitch_normal"] = rad_to_deg(r.rotation.x)
				_next()
		2:   # rilascio: frenata a rampa (1 s) poi folle
			main.input_override = _inp()
			if t > 2.0:
				dati["v_dopo_rilascio"] = r.velocita_avanti()
				_next()
		3:   # rotazione sul posto NORMAL 2 s
			main.input_override = _inp(0, 0, 1.0)
			if t > 2.0:
				dati["w_rot"] = r.angular_velocity.y
				dati["spost_rot"] = Vector2(r.linear_velocity.x, r.linear_velocity.z).length()
				_next()
		4:
			main.input_override = _inp()
			if t > 1.5:
				main.ricomincia()
				root.get_node("Parametri").valori["RAMPA_ATTIVA"] = false
				main._applica_parametri()
				_next()
		5:   # senza rampa: stick avanti tutto in NORMAL -> catena rotta?
			main.input_override = _inp(0, -1)
			if t > 1.0:
				dati["catena_senza_rampa_normal"] = r.chain_ok.duplicate()
				main.ricomincia()
				_next()
		50:  # senza rampa, stick a meta' in FAST (p = 0,47)
			main.input_override = _inp(0, -0.5, 0, 0, 1.0)
			if t > 1.0:
				dati["catena_senza_rampa_fast_meta"] = r.chain_ok.duplicate()
				root.get_node("Parametri").valori["RAMPA_ATTIVA"] = true
				main._applica_parametri()
				main.ricomincia()
				_next()
		6:   # raccolta: pick up acceso, POLLEN davanti al robot
			main.input_override = _inp(0, 0, 0, 0, 0, true)
			if t < dt * 1.5:
				var xf: Transform3D = r.global_transform
				var p: Vector3 = xf * Vector3(0, 0, -0.45)
				p.y = main.campo.tile_top + Campo.POLLEN_D / 2.0 + 0.002
				main.campo.crea_pollen(p)
			if t > 0.3:
				main.input_override = _inp(0, -0.7, 0, 1.0)   # SLOW avanti
			if t > 4.0:
				dati["pollen_dentro"] = r.pollen_dentro
				_next()
		7:
			for k in dati:
				print(k, " = ", dati[k])
			quit(0)
	return false


func _next() -> void:
	fase = 50 if fase == 5 else (6 if fase == 50 else fase + 1)
	t = 0.0
