extends SceneTree
## POLLEN davanti all'angolo del robot (fuori dalla bocca da 22 cm): con il pick up acceso la
## prende solo se le Gecko laterali girano (L1 tenuto).
var main: Node
var t := 0.0
var prova := 0
var risultati := []
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _physics_process(dt: float) -> bool:
	t += dt
	var r = main.robot
	var gecko := prova == 1
	if absf(t - 0.5) < dt / 2:
		root.get_node("Parametri").sfida = "percorso"
		main.ricomincia()
		main.campo.pulisci_elementi()
		for c in main.sfide.coni:
			c.queue_free()
		main.sfide.coni.clear()
		r.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.5, main.campo.tile_top, 1.2))
		r.reset_physics_interpolation()
		var p: Vector3 = r.global_transform * Vector3(0.16, 0, -0.33)
		p.y = main.campo.tile_top + Campo.POLLEN_D / 2.0 + 0.002
		main.campo.crea_pollen(p)
	var inp := {"left_x": 0.0, "left_y": 0.0, "right_x": 0.0, "lt": 1.0, "rt": 0.0, "a": absf(t - 0.6) < dt, "b": false, "lancia": false, "espelli": false, "gecko": gecko}
	if t > 1.0:
		inp["left_y"] = -0.5   # SLOW avanti piano
	main.input_override = inp
	if t > 3.5:
		risultati.append("GECKO %s: POLLEN presa = %s" % ["accese" if gecko else "spente", str(r.pollen_dentro > 0)])
		prova += 1
		t = 0.0
		if prova >= 2:
			for x in risultati:
				print(x)
			quit(0)
	return false
