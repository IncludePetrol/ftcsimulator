extends SceneTree
## Robot che spinge le palline col pick up spento.
##  1) va contro una POLLEN ferma e poi si ferma: la palla deve proseguire per inerzia;
##  2) attraversa un campo pieno di POLLEN: quante restano incastrate sotto / dentro il robot.
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://tests/spinta_check.gd
var main: Node
var t := 0.0
var prova := 0
var palla: RigidBody3D
var dati := {"max_robot_v": 0.0, "stop_x": 0.0, "guida": true}
const PROVE := [   # [modo, potenza]
	["urto", 0.5], ["urto", 1.0], ["urto_fast", 1.0], ["campo", 0.7],
]


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _inp(ly: float, fast := false) -> Dictionary:
	return {"left_x": 0.0, "left_y": ly, "right_x": 0.0, "lt": 0.0, "rt": 1.0 if fast else 0.0, "a": false,
			"b": false, "lancia": false, "espelli": false}


func _physics_process(dt: float) -> bool:
	t += dt
	var r = main.robot
	var p: Array = PROVE[prova]
	var x0 := -1.2
	if absf(t - 0.5) < dt / 2:
		root.get_node("Parametri").sfida = "libera"
		main.ricomincia()
		main.campo.pulisci_elementi()
		var b := Basis.looking_at(Vector3(1, 0, 0), Vector3.UP)
		r.global_transform = Transform3D(b, Vector3(x0, main.campo.tile_top, 1.0))   # corsia libera tra HIVE e FLOWER
		r.reset_physics_interpolation()
		dati = {"max_robot_v": 0.0, "stop_x": 0.0, "guida": true}
		if p[0] == "campo":
			for i in 7:
				for j in 5:
					main.campo.crea_pollen(Vector3(-0.7 + i * 0.22, main.campo.tile_top + 0.037, 0.78 + j * 0.11))
		else:
			palla = main.campo.crea_pollen(Vector3(x0 + 0.6, main.campo.tile_top + 0.037, 1.0))
	var naso_x: float = (r.global_transform * Vector3(0, 0, -0.26)).x
	if p[0] == "campo":
		dati["guida"] = naso_x < 1.0
	elif dati["guida"] and naso_x > x0 + 0.6 + 0.35:
		dati["guida"] = false   # ha spinto la palla per ~35 cm: molla lo stick
	var guida: bool = t > 1.0 and t < 6.0 and dati["guida"]
	main.input_override = _inp(-p[1] if guida else 0.0, p[0] == "urto_fast")
	dati["max_robot_v"] = maxf(dati["max_robot_v"], r.linear_velocity.length())
	if p[0] != "campo" and t > 1.0 and is_instance_valid(palla) and fmod(t, 0.25) < dt and OS.get_cmdline_user_args().has("--traccia"):
		var lq: Vector3 = r.global_transform.affine_inverse() * palla.global_position
		print("   t %.2f guida %s  muso %.3f  palla (%.3f loc z %.3f y %.3f) v palla %.2f  v robot %.2f" % [t, guida, naso_x, palla.global_position.x, lq.z, lq.y, palla.linear_velocity.length(), r.linear_velocity.length()])
	if p[0] != "campo" and t > 1.0 and is_instance_valid(palla):
		var vh := Vector2(r.linear_velocity.x, r.linear_velocity.z).length()
		if not guida and dati["stop_x"] == 0.0 and vh < 0.01:
			dati["stop_x"] = (r.global_transform * Vector3(0, 0, -0.26)).x   # muso a robot fermo
	if t > 9.0:
		var inv: Transform3D = r.global_transform.affine_inverse()
		if p[0] == "campo":
			var sotto := 0
			var bocca := 0
			for e in main.campo.elementi:
				var lp: Vector3 = inv * e.global_position
				if absf(lp.x) < 0.213 and lp.z > -0.26 and lp.z < 0.192:
					if lp.z > -0.11:
						sotto += 1
					else:
						bocca += 1
			print("CAMPO    potenza %.1f: palline sotto il telaio %d, nella bocca %d (su %d)" % [p[1], sotto, bocca, main.campo.elementi.size()])
		else:
			var naso: float = dati["stop_x"]
			var px: float = palla.global_position.x - 0.0355
			var lp2: Vector3 = inv * palla.global_position
			print("     palla x %.3f  muso x %.3f  palla locale (%.3f, %.3f, %.3f)  v robot %.3f  stop_x %.3f" % [palla.global_position.x, (r.global_transform * Vector3(0, 0, -0.26)).x, lp2.x, lp2.y, lp2.z, r.linear_velocity.length(), naso])
			print("URTO %-5s potenza %.1f  v robot max %.2f m/s  ->  palla davanti al muso di %.2f m a robot fermo  (palla in bocca: %s)" % [
					"FAST" if p[0] == "urto_fast" else "", p[1], dati["max_robot_v"], px - naso,
					str((inv * palla.global_position).z > -0.26)])
		prova += 1
		t = 0.0
		if prova >= PROVE.size():
			quit()
	return false
