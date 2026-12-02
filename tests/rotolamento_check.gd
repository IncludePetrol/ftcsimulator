extends SceneTree
## Palline sul foam: quanta strada fanno e dopo quanto si fermano, partendo gia' in rotolamento.
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://tests/rotolamento_check.gd
var main: Node
var t := 0.0
var palle := []   # [corpo, tipo, v0, partenza, fermo_t, strada]
var avviato := false
var tutte_t := -1.0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _physics_process(dt: float) -> bool:
	t += dt
	if not avviato and t > 0.5:
		avviato = true
		root.get_node("Parametri").sfida = "libera"
		main.ricomincia()
		main.campo.pulisci_elementi()
		main.robot.global_position = Vector3(1.2, main.campo.tile_top, 1.2)
		var z := -1.3
		for tipo in ["pollen", "nectar"]:
			for v0 in [0.3, 0.6, 1.0, 2.0]:
				var r: float = (0.0711 if tipo == "pollen" else 0.0914) / 2.0
				var p := Vector3(-1.6, main.campo.tile_top + r + 0.001, z)
				var b: RigidBody3D = main.campo.crea_pollen(p) if tipo == "pollen" else main.campo.crea_nectar(p, "rosso")
				b.linear_velocity = Vector3(v0, 0, 0)
				b.angular_velocity = Vector3(0, 0, -v0 / r)   # gia' in rotolamento puro
				palle.append([b, tipo, v0, p, -1.0, 0.0])
				z += 0.32
		t = 0.0
		return false
	if not avviato:
		return false
	if OS.get_cmdline_user_args().has("--traccia") and fmod(t, 1.0) < dt:
		var b0: RigidBody3D = palle[0][0]
		print("  t %4.1f  pos (%.3f, %.4f, %.3f)  v (%.3f, %.3f, %.3f)  w (%.2f, %.2f, %.2f)" % [t, b0.global_position.x, b0.global_position.y - main.campo.tile_top, b0.global_position.z,
				b0.linear_velocity.x, b0.linear_velocity.y, b0.linear_velocity.z, b0.angular_velocity.x, b0.angular_velocity.y, b0.angular_velocity.z])
	var tutte := true
	for a in palle:
		var b: RigidBody3D = a[0]
		if a[4] < 0.0:
			if t > 0.2 and b.linear_velocity.length() < 0.01:
				a[4] = t
				a[5] = b.global_position.x - a[3].x
			else:
				tutte = false
	if tutte and tutte_t < 0.0:
		tutte_t = t
	if (tutte and t > tutte_t + 2.5) or t > 20.0:
		for a in palle:
			var b: RigidBody3D = a[0]
			var strada: float = a[5] if a[4] >= 0.0 else b.global_position.x - a[3].x
			print("%-6s v0 %.1f m/s  ->  strada %.2f m  ferma dopo %s  dorme %s" % [a[1], a[2], strada,
					("%.1f s" % a[4]) if a[4] >= 0.0 else "MAI (v %.3f m/s)" % b.linear_velocity.length(), b.sleeping])
		quit()
	return false
