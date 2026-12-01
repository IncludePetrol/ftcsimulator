extends SceneTree
## Tiri nella CELL che contiene gia' i 3 NECTAR della partita.
var main: Node
var t := 0.0
var combos := []
var cur := {}
var b: RigidBody3D
var tot := {}
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for dz in [0.95, 1.05, 1.15, 1.25]:
		for k in 3:
			combos.append({"dz": dz})
func _physics_process(dt: float) -> bool:
	t += dt
	var h = main.campo.hives["rossa"]
	if t < 0.6:
		return false
	if absf(t - 0.6) < dt:
		root.get_node("Parametri").sfida = "partita"
		main.ricomincia()
		return false
	if cur.is_empty():
		if combos.is_empty():
			for k in tot:
				print("distanza %.2f m: POLLEN rimaste nella CELL %d / 3" % [k, tot[k]])
			quit(0)
			return false
		cur = combos.pop_front()
		var xf: Transform3D = h.nodo.global_transform
		var c: Vector3 = xf * h.celle[h.cella_su_locale()].get_center()
		var r = main.robot
		r.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, main.campo.tile_top, c.z + cur["dz"]))
		r.linear_velocity = Vector3.ZERO
		r.angular_velocity = Vector3.ZERO
		b = main.campo.crea_pollen(main.robot_cad.punto_lancio())
		b.linear_velocity = main.robot_cad.direzione_lancio(71.0) * 5.8
		b.add_collision_exception_with(r)
		cur["t0"] = t
	elif t - cur["t0"] > 2.5:
		var dentro: bool = h.elementi_in_cella_su(main.campo.elementi).has(b)
		tot[cur["dz"]] = tot.get(cur["dz"], 0) + (1 if dentro else 0)
		if is_instance_valid(b) and not dentro:
			main.campo.elementi.erase(b)
			b.queue_free()
		if h.in_movimento() or h._pos == 1:
			h.reset()
		cur = {}
	return false
