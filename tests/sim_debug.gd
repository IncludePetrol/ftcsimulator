extends SceneTree
var main: Node
var t := 0.0
var n := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _physics_process(dt: float) -> bool:
	t += dt
	n += 1
	var r: Robot = main.robot
	main.input_override = {"left_x": 0.0, "left_y": (-1.0 if t > 0.5 else 0.0), "right_x": 0.0, "lt": 0.0, "rt": 0.0, "a": false, "b": false}
	if n % 12 == 0:
		print("t=%.2f p=%.3f/%.3f w=%.2f/%.2f v=%.3f stress=%.3f/%.3f ok=%s load=%s y=%.4f pitch=%.2f" % [t, r.power_left, r.power_right, r.omega_side[0], r.omega_side[1], r.velocita_avanti(), r.chain_stress[0], r.chain_stress[1], str(r.chain_ok), str(r.wheel_load.map(func(x): return snappedf(x, 0.1))), r.global_position.y, rad_to_deg(r.rotation.x)])
	if t > 2.2:
		quit(0)
	return false
