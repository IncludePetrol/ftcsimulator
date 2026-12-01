extends SceneTree
## Partita completa in tempo reale (~2:40): fasi, TIP, NECTAR, punteggio finale.
var main: Node
var t := 0.0
var fatto := false
var log := []
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	root.get_node("Parametri").sfida = "partita"
func _physics_process(dt: float) -> bool:
	t += dt
	var s = main.sfide
	var r: Robot = main.robot
	if absf(t - 0.5) < dt / 2:
		main.sfide.messaggio.connect(func(a, b, c): log.append("MESSAGGIO: %s | %s" % [a, b]))
		root.get_node("Parametri").sfida = "partita"
		main.ricomincia()
	main.input_override = {"left_x": 0.0, "left_y": 0.0, "right_x": 0.0, "lt": 0.0, "rt": 0.0, "a": false, "b": false, "lancia": false, "espelli": false}
	if absf(t - 2.0) < dt / 2:
		log.append("inizio: fase=%s bloccato=%s pollen nel robot=%d" % [s.fase, r.bloccato, r.pollen_dentro])
	if t > 2.0 and t < 2.6:
		main.input_override["left_y"] = -0.4   # primo movimento: parte il cronometro
	if s.in_corso and not fatto and s.tempo > 3.0:
		fatto = true
		var h = main.campo.hives["rossa"]
		var c: Vector3 = h.nodo.global_transform * h.celle[h.cella_su_locale()].get_center()
		r.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, main.campo.tile_top, c.z + 1.1))
		r.linear_velocity = Vector3.ZERO
		r.angular_velocity = Vector3.ZERO
		r.reset_physics_interpolation()
		r.volano_on = true
		log.append("TELEOP: carico iniziale CELL rossa %.2f (3 NECTAR)" % h.carico_su)
	if fatto and s.fase == "TELEOP" and s.tempo > 4.5 and s.tempo < 8.5 and fmod(s.tempo, 1.0) < 0.05:
		main.input_override["lancia"] = true
	if fatto and absf(s.tempo - 4.6) < dt / 2:
		log.append("prima del tiro: pos %s yaw %.2f pollen %d volano %.2f bloccato %s" % [r.global_position, r.global_rotation.y, r.pollen_dentro, r.volano, r.bloccato])
	if fatto and absf(s.tempo - 9.5) < dt / 2:
		log.append("dopo il tiro: pollen nel robot %d, nella CELL %d" % [r.pollen_dentro, main.campo.hives["rossa"].elementi_in_cella_su(main.campo.elementi).size()])
	if fatto and absf(s.tempo - 12.0) < dt / 2 and s.fase == "TELEOP":
		log.append("TELEOP 8 s: TIP rossa=%s, NECTAR fuori rimasti=%d, punteggio=%s" % [str(s.punteggio.tip["rossa"]), s._nectar_fuori["rosso"].size(), str(s.ultimo_punteggio.get("rossa", {}).get("totale"))])
	if s.finita and main._fine_t >= 1000.0:
		var d = s.ultimo_punteggio["rossa"]
		log.append("FINE: rossa %d blu %d | dettaglio rossa %s" % [d["totale"], s.ultimo_punteggio["blu"]["totale"], str(d)])
		for x in log:
			print(x)
		quit(0)
	if t > 30.0 and "--breve" in OS.get_cmdline_user_args():
		for x in log:
			print(x)
		quit(0)
	if t > 200.0:
		for x in log:
			print(x)
		print("TIMEOUT fase=", s.fase)
		quit(1)
	return false
