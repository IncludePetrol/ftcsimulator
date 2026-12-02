extends SceneTree
## Robot contro un FLOWER: il muso basso deve passare sotto il bordo del fiore (~10 cm) e stare
## sopra la base (9 mm), come col robot vero; da li' pick up + Gecko tirano fuori le POLLEN.
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://tests/fiore_robot_check.gd
var main: Node
var t := 0.0
var prova := 0
var naso_max := -9.0
var beccheggio_max := 0.0
var inizio := 0
const PROVE := [   # [spostamento laterale (m), pick up + Gecko]
	[0.0, false], [0.0, true], [0.10, true], [-0.10, true], [0.12, true], [-0.12, true], [0.14, true], [-0.14, true],
]
const BORDO_X := 1.667     # faccia del FLOWER_EN verso il campo
const CENTRO := Vector2(1.745, -0.594)


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _physics_process(dt: float) -> bool:
	t += dt
	var r = main.robot
	var p: Array = PROVE[prova]
	if absf(t - 0.5) < dt / 2:
		root.get_node("Parametri").sfida = "libera"
		main.ricomincia()
		main.campo.pulisci_elementi()
		for y in [0.05052, 0.12393, 0.19733, 0.27074]:   # pila di POLLEN nel FLOWER (allestimento)
			main.campo.crea_pollen(Vector3(1.72822, y + 0.002, -0.59417))
		var b := Basis.looking_at(Vector3(1, 0, 0), Vector3.UP)
		r.global_transform = Transform3D(b, Vector3(BORDO_X - 0.26 - 0.15, main.campo.tile_top, CENTRO.y + p[0]))
		r.reset_physics_interpolation()
		naso_max = -9.0
		beccheggio_max = 0.0
		inizio = r.pollen_dentro
	var acceso: bool = p[1] and t > 0.6 and t < 0.65
	var inp := {"left_x": 0.0, "left_y": 0.0, "right_x": 0.0, "lt": 1.0, "rt": 0.0, "a": acceso, "b": false,
			"lancia": false, "espelli": false, "gecko": p[1] and t > 0.6}
	if t > 1.0:
		inp["left_y"] = -1.0   # SLOW avanti
	main.input_override = inp
	if t > 1.0:
		var naso: Vector3 = r.global_transform * Vector3(0, 0, -0.26)
		naso_max = maxf(naso_max, naso.x)
		var su: Vector3 = r.global_transform.basis.y
		beccheggio_max = maxf(beccheggio_max, rad_to_deg(acos(clampf(su.y, -1.0, 1.0))))
	if OS.get_cmdline_user_args().has("--debug") and p[1] and fmod(t, 0.5) < dt:
		var e = main.campo.elementi[0] if not main.campo.elementi.is_empty() else null
		if e and is_instance_valid(e):
			var lp: Vector3 = r.global_transform.affine_inverse() * e.global_position
			print("   t %.1f  rulli %.0f  gecko %s  palla locale (%.3f, %.3f, %.3f)  dorme %s  presa %s" % [t, r.roller_speed, r.gecko_on, lp.x, lp.y, lp.z, e.sleeping, e.has_meta("presa")])
	if t > 6.0:
		var sotto := naso_max - BORDO_X
		var esito := "muso sotto il bordo del fiore di %.1f cm" % (sotto * 100.0)
		print("FLOWER  laterale %+.2f m  %s  ->  %s  inclinazione max %.1f gradi  POLLEN prese %d" % [
				p[0], "pick up+Gecko" if p[1] else "solo guida   ", esito, beccheggio_max, r.pollen_dentro - inizio])
		prova += 1
		t = 0.0
		if prova >= PROVE.size():
			quit()
	return false
