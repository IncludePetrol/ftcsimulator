extends SceneTree
## Taratura della rotazione: imbardata in curva a bassa potenza (SLOW), curva piena NORMAL,
## rotazione sul posto, deriva in rettilineo. Confronto con la cinematica ideale (senza slittamenti).
##   godot --headless --path . -s res://tests/rotazione_check.gd

var main: Node
var t := 0.0
var prove := []
var cur := {}
var rig_list := [6.0]
var yaw0 := 0.0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for a in OS.get_cmdline_user_args():
		rig_list = []
		for x in a.split(","):
			rig_list.append(float(x))
	for rig in rig_list:
		prove.append({"rig": rig, "nome": "SLOW curva (come screenshot)", "inp": [-0.9, -0.45, 0.0, 1.0, 0.0]})
		prove.append({"rig": rig, "nome": "SLOW curva leggera (X=0,35)", "inp": [-0.35, -0.6, 0.0, 1.0, 0.0]})
		prove.append({"rig": rig, "nome": "NORMAL curva piena", "inp": [-1.0, -1.0, 0.0, 0.0, 0.0]})
		prove.append({"rig": rig, "nome": "NORMAL rotazione sul posto", "inp": [0.0, 0.0, 1.0, 0.0, 0.0]})
		prove.append({"rig": rig, "nome": "NORMAL dritto", "inp": [0.0, -1.0, 0.0, 0.0, 0.0]})


func _physics_process(dt: float) -> bool:
	var r: Robot = main.robot
	if cur.is_empty():
		if prove.is_empty():
			quit(0)
			return false
		cur = prove.pop_front()
		main.ricomincia()
		main.campo.pulisci_elementi()
		r.rigidezza_deriva = cur["rig"]
		r.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-1.0, main.campo.tile_top + 0.002, 1.25))
		r.linear_velocity = Vector3.ZERO
		r.angular_velocity = Vector3.ZERO
		t = 0.0
	t += dt
	var i: Array = cur["inp"]
	main.input_override = {"left_x": i[0], "left_y": i[1], "right_x": i[2], "lt": i[3], "rt": i[4], "a": false, "b": false, "lancia": false, "espelli": false}
	if absf(t - 1.0) < dt / 2:
		yaw0 = r.global_rotation.y
	if t > 3.0:
		var w := r.angular_velocity.y
		var vl: float = main.logica.left_power * r.vmax
		var vr: float = main.logica.right_power * r.vmax
		var w_ideale := (vr - vl) / (2.0 * r.wheel_x)   # + = verso sinistra
		print("rig %4.1f | %-30s | motori SX %.2f DX %.2f | imbardata %.2f rad/s (ideale %.2f) | v %.2f m/s | rotazione 1-3 s %+.0f gradi" % [
			cur["rig"], cur["nome"], main.logica.left_power, main.logica.right_power, w, w_ideale,
			r.velocita_avanti(), rad_to_deg(wrapf(r.global_rotation.y - yaw0, -PI, PI))])
		cur = {}
	return false
