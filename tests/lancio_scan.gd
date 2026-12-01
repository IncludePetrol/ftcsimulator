extends SceneTree
## Scansione: da dove e come si centra la CELL in alto della HIVE rossa.
var main: Node
var t := 0.0
var combos := []
var cur := {}
var b: RigidBody3D
var ok := []
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for dz in [0.85, 0.95, 1.05, 1.15, 1.25]:
		for ang in [71.0]:
			for vel in [5.2, 5.5, 5.8, 6.1, 6.4]:
				combos.append({"dz": dz, "ang": ang, "vel": vel})
func _physics_process(dt: float) -> bool:
	t += dt
	var h: Hive = main.campo.hives["rossa"]
	if t < 0.5:
		return false
	if cur.is_empty():
		if combos.is_empty():
			print("FUNZIONANO: ", ok.size())
			for o in ok:
				print(o)
			quit(0)
			return false
		cur = combos.pop_front()
		main.campo.pulisci_elementi()
		var xf: Transform3D = h.nodo.global_transform
		var c: Vector3 = xf * h.celle[h.cella_su_locale()].get_center()
		var r: Robot = main.robot
		# robot a sud della cella (+Z) con il RETRO verso la cella (il lanciatore tira dal retro)
		r.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, main.campo.tile_top, c.z + cur["dz"]))
		r.linear_velocity = Vector3.ZERO
		r.angular_velocity = Vector3.ZERO
		b = main.campo.crea_pollen(main.robot_cad.punto_lancio())
		b.linear_velocity = main.robot_cad.direzione_lancio(cur["ang"]) * cur["vel"]
		b.add_collision_exception_with(r)
		cur["t0"] = t
	elif t - cur["t0"] > 2.2:
		var n := h.elementi_in_cella_su(main.campo.elementi).size()
		if n > 0:
			ok.append(cur)
		cur = {}
	return false
