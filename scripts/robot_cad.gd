class_name RobotCad
extends RefCounted
## Parte grafica del robot dal CAD goBILDA StarterBot 2026-2027 (3200-2627-0003.step,
## convertito da tools/). Legge assets/models/robot_info.json, prodotto dalla pipeline:
## posizione delle 6 ruote, ingombro del telaio, bocca dell'intake, assi dei rulli.
## Anima ruote, rulli e Gecko; gestisce collisioni del telaio e raccolta POLLEN.

var robot: Robot
var info: Dictionary = {}
var modello: Node3D
var ruote := []          # [{node, lato, idx, base: Basis}]
var rulli := []          # [{node, base: Basis, asse: Vector3, verso: float}]
var gecko := []         # Gecko 72 mm agli angoli: [{node, base, verso}]
var gecko_angolo := 0.0
var gecko_vel := 0.0     # rad/s attuali (servo goBILDA Speed: ~90 RPM)
var _eccezioni := []     # palline lanciate che per ora non urtano il robot
var led: MeshInstance3D
var led_mat: StandardMaterial3D
var _in_volo := []       # POLLEN che stanno entrando: {body, t, da: Vector3}
var _dentro_vis: Array[Node3D] = []
var pollen_scene: PackedScene

# bocca dell'intake (coordinate locali del robot)
var bocca_centro := Vector3(0, 0.05, -0.24)
var bocca_larghezza := 0.30
var bocca_profondita := 0.07
var fondo_intake := -0.11      # z locale dove finisce l'intake (dietro i rulli REX)
# profilo del muso misurato sul CAD (altezze sopra l'origine del robot = piano delle piastrelle)
const LABBRO_Z := -0.22        # fin qui (dalla punta) il muso e' basso
const LABBRO_H := 0.092        # altezza del labbro davanti (CAD: 0,069-0,091)
const MUSO_H := 0.182          # altezza del frontale dietro il labbro (CAD: fino a 0,180)
# rulli dell'intake FERMI (pick up spento o robot pieno): fanno da paratia sulla linea dei rulli,
# la palla viene spinta invece di finire 10 cm dentro la bocca, sotto la traversa
var _paratia: CollisionShape3D


func costruisci(r: Robot) -> void:
	robot = r
	var f := FileAccess.open("res://assets/models/robot_info.json", FileAccess.READ)
	if f:
		info = JSON.parse_string(f.get_as_text())
	_geometria()
	robot._build_wheels()
	if ResourceLoader.exists("res://assets/models/robot_starterbot.glb"):
		modello = load("res://assets/models/robot_starterbot.glb").instantiate()
		robot.add_child(modello)
		_collega_parti()
	else:
		_robot_semplice()
	_collisioni()
	_led()
	if ResourceLoader.exists("res://assets/models/pollen.glb"):
		pollen_scene = load("res://assets/models/pollen.glb")


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _geometria() -> void:
	if info.has("raggio_ruota"):
		robot.wheel_radius = info["raggio_ruota"]
	if info.has("ruote"):
		robot.wheel_defs.clear()
		var xs := 0.0
		for w in info["ruote"]:
			robot.wheel_defs.append({
				"lato": int(w["lato"]), "idx": int(w["idx"]), "centro": _v(w["centro"]),
				"omni": bool(w["omni"]), "motrice": bool(w["motrice"]),
			})
			xs += absf(float(w["centro"][0]))
		robot.wheel_x = xs / info["ruote"].size()
		robot.omni_front = info.get("omni_davanti", robot.omni_front)
	if info.has("baricentro"):
		robot.baricentro = _v(info["baricentro"])
	if info.has("intake"):
		bocca_centro = _v(info["intake"]["centro"])
		bocca_larghezza = info["intake"]["larghezza"]
	var mn := _v(info.get("telaio_min", [-0.2, 0.0, -0.22]))
	var mx := _v(info.get("telaio_max", [0.2, 0.3, 0.22]))
	robot.ingombro = mx - mn


func _collega_parti() -> void:
	for w in info.get("ruote", []):
		var n := modello.find_child(w["nome"], true, false) as Node3D
		if n:
			ruote.append({"node": n, "lato": int(w["lato"]), "idx": int(w["idx"]), "base": n.transform.basis})
	for g in info.get("gecko", []):
		var n := modello.find_child(g["nome"], true, false) as Node3D
		if n:
			gecko.append({"node": n, "base": n.transform.basis, "verso": float(g["verso"])})
	for a in info.get("rulli", []):
		var n := modello.find_child(a["nome"], true, false) as Node3D
		if n:
			rulli.append({"node": n, "base": n.transform.basis, "asse": _v(a["asse"]).normalized(), "verso": float(a.get("verso", 1.0)), "rapporto": float(a.get("rapporto", 1.0))})
	for mi in modello.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _collisioni() -> void:
	# Telaio: box sopra le ruote (le ruote non collidono: sono i raycast).
	# Davanti resta libera la bocca dell'intake, con due "guance" laterali.
	var mn := _v(info.get("telaio_min", [-0.2, 0.0, -0.22]))
	var mx := _v(info.get("telaio_max", [0.2, 0.3, 0.22]))
	var luce := float(info.get("luce_terra", 0.02))
	var front := fondo_intake    # il telaio "pieno" inizia dietro i rulli dell'intake
	# corpo principale
	_box(Vector3(mx.x - mn.x, mx.y - luce, mx.z - front), Vector3((mn.x + mx.x) / 2, (luce + mx.y) / 2, (front + mx.z) / 2))
	# Muso a gradini, come nel CAD (tests/robot_profilo.gd): i primi ~4 cm sono bassi
	# (LABBRO_H) e poi il frontale sale a MUSO_H. Cosi' il muso passa sotto il bordo dei FLOWER
	# (a ~10 cm da terra) e sta sopra la loro base, come col robot vero: da li' le Gecko
	# tirano fuori le palline.
	var labbro_z := maxf(LABBRO_Z, mn.z + 0.01)
	# guance ai lati della bocca: labbro basso davanti, piu' alte dietro
	var gw := ((mx.x - mn.x) - bocca_larghezza) / 2.0
	if gw > 0.01:
		for s in [-1.0, 1.0]:
			var cx: float = s * (bocca_larghezza / 2.0 + gw / 2.0)
			_box(Vector3(gw, LABBRO_H - luce, labbro_z - mn.z), Vector3(cx, (luce + LABBRO_H) / 2.0, (mn.z + labbro_z) / 2.0))
			_box(Vector3(gw, MUSO_H - luce, front - labbro_z), Vector3(cx, (luce + MUSO_H) / 2.0, (labbro_z + front) / 2.0))
	# traversa sopra la bocca (le POLLEN passano sotto), dal labbro in poi
	var top := bocca_centro.y + Campo.POLLEN_D * 0.75
	if MUSO_H > top + 0.02:
		_box(Vector3(mx.x - mn.x, MUSO_H - top, front - labbro_z), Vector3((mn.x + mx.x) / 2, (top + MUSO_H) / 2, (labbro_z + front) / 2))
	# paratia dei rulli fermi: dalla linea dei rulli fino al telaio, larga quanto la bocca
	var zr := bocca_centro.z
	_paratia = _box(Vector3(bocca_larghezza, top - luce, front - zr), Vector3(0, (luce + top) / 2.0, (zr + front) / 2.0))


func _box(size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	robot.add_child(cs)
	return cs


func _led() -> void:
	led = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.004
	s.height = 0.008
	led.mesh = s
	led_mat = StandardMaterial3D.new()
	led_mat.emission_enabled = true
	led_mat.emission_energy_multiplier = 4.0
	led.material_override = led_mat
	led.position = _v(info.get("led", [0.0, 0.12, 0.1]))
	robot.add_child(led)


func _robot_semplice() -> void:
	# Ripiego se manca il CAD: telaio + 6 ruote
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.77, 0.8)
	mat.metallic = 0.8
	mat.roughness = 0.35
	var t := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(robot.wheel_x * 2 - 0.05, 0.05, 0.42)
	t.mesh = b
	t.material_override = mat
	t.position.y = 0.07
	robot.add_child(t)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.08, 0.08, 0.08)
	gm.roughness = 0.9
	for side in 2:
		for i in 3:
			var n := Node3D.new()
			var x := -robot.wheel_x if side == 0 else robot.wheel_x
			n.position = Vector3(x, robot.wheel_radius - (robot.drop_center if i == 1 else 0.0), robot.wheel_z[i])
			var c := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = robot.wheel_radius
			cm.bottom_radius = robot.wheel_radius
			cm.height = 0.03
			c.mesh = cm
			c.rotation.z = PI / 2
			c.material_override = gm
			n.add_child(c)
			var spoke := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.032, 0.07, 0.01)
			spoke.mesh = sb
			spoke.material_override = mat
			n.add_child(spoke)
			robot.add_child(n)
			ruote.append({"node": n, "lato": side, "idx": i, "base": n.transform.basis})


func anima(_dt: float) -> void:
	for w in ruote:
		var n: Node3D = w["node"]
		var a := robot.wheel_visual_angle(w["lato"], w["idx"])
		# avanti = -Z: la ruota gira attorno a X con segno negativo
		n.transform.basis = Basis(Vector3.RIGHT, -a) * w["base"]
	for r in rulli:
		var n2: Node3D = r["node"]
		n2.transform.basis = Basis(r["asse"], robot.roller_angle * r["verso"] * r["rapporto"]) * r["base"]
	for g in gecko:
		var n3: Node3D = g["node"]
		n3.transform.basis = Basis(Vector3.UP, gecko_angolo * g["verso"]) * g["base"]
	led_mat.albedo_color = robot.get_meta("led", Color(0, 1, 0)) if robot.has_meta("led") else Color(0, 1, 0)
	led_mat.emission = led_mat.albedo_color


func svuota() -> void:
	for e in _in_volo:
		if is_instance_valid(e["body"]):
			e["body"].queue_free()
	_in_volo.clear()
	for v in _dentro_vis:
		v.queue_free()
	_dentro_vis.clear()


## Raccolta POLLEN: se il pick up gira e una POLLEN e' nella bocca, i rulli la tirano dentro.
## Con il pick up spento le POLLEN urtano il telaio e vengono spinte (fisica normale).
func intake(campo: Campo, sfide: Sfide) -> void:
	var xf := robot.global_transform
	var inv := xf.affine_inverse()
	var giri := robot.roller_speed
	var attivo := giri > 25.0 and not robot.pieno()
	var dt := 1.0 / Engine.physics_ticks_per_second
	# rulli fermi (o robot pieno che non prende piu'): la bocca e' chiusa dai rulli; quando
	# girano in avanti la palla passa e viene presa, all'indietro esce (espelli)
	if _paratia:
		var chiusa := not attivo and not robot.roller_reverse
		if _paratia.disabled == chiusa:
			_paratia.set_deferred("disabled", not chiusa)
	# Gecko 72 mm sui servo: accelerano in ~0,15 s; convogliano verso la bocca le POLLEN che
	# arrivano di lato (presa larga ~ tutta la larghezza del robot invece dei 22 cm della bocca)
	var gecko_target := 9.4 if (robot.gecko_on and not robot.bloccato) else 0.0
	gecko_vel += (gecko_target - gecko_vel) * clampf(dt / 0.15, 0.0, 1.0)
	gecko_angolo = fmod(gecko_angolo + gecko_vel * dt, TAU)
	if gecko_vel > 2.0:
		var meta_larg := robot.ingombro.x / 2.0 + 0.03
		for e in campo.elementi:
			if not is_instance_valid(e) or e.has_meta("presa") or e.freeze:
				continue
			var lp := inv * e.global_position
			var d := lp - bocca_centro
			if absf(d.x) < meta_larg and absf(d.x) > bocca_larghezza * 0.3 and d.z > -0.11 and d.z < 0.03 and lp.y < 0.09:
				# le Gecko girano verso l'interno: spingono la palla verso il centro e dentro
				var verso := Vector3(-signf(d.x), 0, 0.35).normalized()
				e.sleeping = false   # una palla ferma "dorme" e ignorerebbe la forza
				e.apply_central_force(xf.basis * verso * 0.9 * gecko_vel / 9.4)
				e.set_meta("spinta", Engine.get_physics_frames())   # la resistenza del foam la lascia stare
	if attivo:
		for e in campo.elementi:
			if not is_instance_valid(e) or not e.is_in_group("pollen") or e.has_meta("presa"):
				continue
			var lp := inv * e.global_position
			var d := lp - bocca_centro
			if absf(d.x) < bocca_larghezza / 2.0 and d.z > -bocca_profondita and d.z < bocca_profondita and lp.y < bocca_centro.y + 0.08:
				# i rulli afferrano la palla: forza verso l'interno e contro il pavimento
				var verso_dentro := xf.basis * Vector3(0, -0.4, 1).normalized()
				e.sleeping = false   # una palla ferma "dorme" e ignorerebbe la forza
				e.apply_central_force(verso_dentro * 3.0 * giri / 300.0)
				e.set_meta("spinta", Engine.get_physics_frames())
				if d.z > 0.0:   # sotto le Gecko: presa
					e.set_meta("presa", true)
					e.freeze = true
					e.collision_layer = 0
					e.collision_mask = 0
					_in_volo.append({"body": e, "t": 0.0, "da": lp})
					robot.pollen_dentro += 1
					sfide.pollen_raccolta()
					sfide.testo.emit(e.global_position, "+1", false)
	# animazione: la palla rotola sui rulli ed entra nel robot
	for i in range(_in_volo.size() - 1, -1, -1):
		var v = _in_volo[i]
		var b: RigidBody3D = v["body"]
		if not is_instance_valid(b):
			_in_volo.remove_at(i)
			continue
		v["t"] += 1.0 / Engine.physics_ticks_per_second
		var k: float = clampf(v["t"] / 0.35, 0.0, 1.0)
		var slot := mini(robot.pollen_dentro - 1, CODA.size() - 1)
		var dentro: Vector3 = CODA[maxi(slot, 0)]
		var lp: Vector3 = (v["da"] as Vector3).lerp(dentro, k)
		lp.y += sin(k * PI) * 0.03
		b.global_position = xf * lp
		b.rotate_object_local(Vector3.RIGHT, -0.4)
		if k >= 1.0:
			campo.elementi.erase(b)
			b.queue_free()
			_in_volo.remove_at(i)
	_aggiorna_dentro()


func _aggiorna_dentro() -> void:
	# fino a 4 POLLEN visibili nel robot
	var n := mini(robot.pollen_dentro, 4)
	while _dentro_vis.size() < n:
		var v: Node3D
		if pollen_scene:
			v = pollen_scene.instantiate()
		else:
			var mi := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = Campo.POLLEN_D / 2.0
			s.height = Campo.POLLEN_D
			mi.mesh = s
			v = mi
		var k := _dentro_vis.size()
		v.position = CODA[mini(k, CODA.size() - 1)]
		robot.add_child(v)
		_dentro_vis.append(v)
	while _dentro_vis.size() > n:
		_dentro_vis.pop_back().queue_free()


# ------------------------------------------------------------------ lanciatore
# Meccanica dal CAD dello StarterBot (3200-2627-0003): l'intake davanti spinge la POLLEN sul
# fondo verso il centro; li' passa sotto il volano (Hogback 96 mm, asse a 12 cm, luce di 75 mm
# sulla lamiera: la palla da 71 mm viene pizzicata). Il volano la spinge sulla lamiera curva
# (1117-0088 "G") che si impenna verso il RETRO: la POLLEN esce dal retro del robot, a 22 cm
# da terra, quasi verticale: ~65 gradi sul CAD, ~71 misurati sul video goBILDA "StarterBot BIOBUZZ Match".
# Nel simulatore: quadrato/X accende il volano, R1/RB lascia passare una POLLEN.

const USCITA_LANCIO := Vector3(0.0, 0.223, 0.158)  # centro palla all'uscita della rampa (locale)
const ANGOLO_RAMPA := 71.0                         # gradi: video goBILDA (CAD: 65 all'ultimo tratto)
# coda delle POLLEN dentro il robot: sul fondo, dalla bocca fino sotto il volano
const CODA := [Vector3(0, 0.08, 0.035), Vector3(0, 0.088, -0.038), Vector3(0, 0.093, -0.11), Vector3(0, 0.09, -0.18)]
const MASSA_POLLEN_LANCIO := 0.032
var _cool := 0.0
var _espelli_t := 0.0
var _mirino: MeshInstance3D
var _mirino_mesh: ImmediateMesh


func direzione_lancio(angolo_gradi: float) -> Vector3:
	# verso il RETRO del robot (+Z locale) e in alto
	var a := deg_to_rad(angolo_gradi)
	return robot.global_transform.basis * Vector3(0, sin(a), cos(a))


func punto_lancio() -> Vector3:
	return robot.global_transform * USCITA_LANCIO


## Da chiamare a ogni passo di fisica.
func lanciatore(dt: float, campo: Campo, lancia: bool, espelli: bool, velocita: float, angolo: float) -> bool:
	_cool -= dt
	_espelli_t -= dt
	robot.roller_reverse = espelli and not robot.bloccato
	var lanciata := false
	if lancia and _cool <= 0.0 and robot.pollen_dentro > 0 and robot.volano > 0.9 and not robot.bloccato:
		_cool = 0.35
		var dir := direzione_lancio(angolo)
		if _spazio_libero(punto_lancio()):
			robot.pollen_dentro -= 1
			var v := dir * velocita * robot.volano + robot.linear_velocity
			var b := campo.crea_pollen(punto_lancio())
			b.linear_velocity = v
			b.angular_velocity = robot.global_transform.basis.x * 25.0   # effetto all'indietro del volano
			b.add_collision_exception_with(robot)
			b.set_meta("lanciata", true)
			_eccezioni.append(b)
			robot.apply_central_impulse(-dir * velocita * MASSA_POLLEN_LANCIO)
			robot.volano *= 0.82        # il volano perde giri a ogni lancio
			lanciata = true
	if robot.roller_reverse and _espelli_t <= 0.0 and robot.pollen_dentro > 0:
		_espelli_t = 0.45
		# la palla nasce nella bocca dell'intake (spazio libero dal telaio) e i rulli la spingono
		# fuori; se davanti c'e' un muro o un'altra palla resta dentro (come nel robot vero)
		var p := robot.global_transform * (bocca_centro + Vector3(0, 0.003, 0.005))
		if _spazio_libero(p, true):
			robot.pollen_dentro -= 1
			var e := campo.crea_pollen(p)
			e.linear_velocity = robot.linear_velocity + (-robot.global_transform.basis.z) * 1.1
	# le palline lanciate tornano a urtare il robot appena ne sono uscite
	var inv2 := robot.global_transform.affine_inverse()
	var box := AABB(Vector3(-robot.ingombro.x / 2.0, 0, -0.27), Vector3(robot.ingombro.x, robot.ingombro.y, 0.5)).grow(Campo.POLLEN_D)
	for i in range(_eccezioni.size() - 1, -1, -1):
		var b2 = _eccezioni[i]
		if not is_instance_valid(b2):
			_eccezioni.remove_at(i)
		elif not box.has_point(inv2 * b2.global_position):
			b2.remove_collision_exception_with(robot)
			_eccezioni.remove_at(i)
	return lanciata


## Una POLLEN in p si compenetrerebbe con qualcosa? (muri, elementi, altre palline; il robot
## e' escluso perche' la palla nasce dentro il suo lanciatore / nella bocca)
func _spazio_libero(p: Vector3, controlla_robot := false) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = Campo.POLLEN_D / 2.0 - 0.002
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, p)
	if not controlla_robot:
		q.exclude = [robot.get_rid()]
	var hit := robot.get_world_3d().direct_space_state.intersect_shape(q, 1)
	return hit.is_empty()


## Linea di mira: traiettoria prevista della POLLEN (L3 / T per mostrarla).
func aggiorna_mirino(visibile: bool, velocita: float, angolo: float, tile_top: float) -> void:
	if _mirino == null:
		_mirino = MeshInstance3D.new()
		_mirino_mesh = ImmediateMesh.new()
		_mirino.mesh = _mirino_mesh
		_mirino.top_level = true
		_mirino.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.85, 0.1, 0.9)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = false
		_mirino.material_override = m
		robot.add_child(_mirino)
	_mirino.visible = visibile
	if not visibile:
		return
	_mirino_mesh.clear_surfaces()
	var p := punto_lancio()
	var v := direzione_lancio(angolo) * velocita + robot.linear_velocity
	var g := Vector3(0, -9.80665, 0)
	var dt := 1.0 / 120.0
	_mirino_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var tratto := true
	for i in 240:
		var q := p + v * dt + g * dt * dt * 0.5
		v = (v + g * dt) * (1.0 - 0.15 * dt)
		if tratto:
			_mirino_mesh.surface_add_vertex(p)
			_mirino_mesh.surface_add_vertex(q)
		if i % 4 == 3:
			tratto = not tratto
		p = q
		if p.y < tile_top:
			break
	_mirino_mesh.surface_end()
