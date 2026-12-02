class_name Campo
extends Node3D
## Campo BIOBUZZ 2026-2027 ricavato dal CAD ufficiale AndyMark am-5850 (vedi tools/).
## Origine: centro del campo, y = 0 = pavimento sotto le piastrelle. Le piastrelle sono
## spesse 0,59 in (15 mm): il robot appoggia su y = tile_top.
##
## Collisioni (BRIEF 3.1): NON si usano le mesh visive dove basta una forma semplice:
##  - pavimento in foam: un box;   - perimetro: 4 box (pareti in policarbonato);
##  - telaio HIVE, HIVE e FLOWER: forme ricavate dalle mesh decimate (servono cavita'
##    vere: le POLLEN stanno DENTRO i FLOWER e le CELL).

# Facce interne del perimetro misurate sul CAD AndyMark: +-1,7913 m (le piastrelle arrivano a
# +-1,7929). Il valore nominale 144 in (3,6576 m) e' all'esterno delle pareti in policarbonato:
# usarlo faceva entrare palline e robot ~4 cm DENTRO le pareti visibili.
const FIELD_SIZE := 3.5826
const HALF := FIELD_SIZE / 2.0
const WALL_H := 0.3048            # 12 in (verificato col CAD in _ready)
const POLLEN_D := 0.0711          # 2.8 in (Competition Manual 9.8)
const NECTAR_D := 0.0914          # 3.6 in
const POLLEN_MASS := 0.032        # kg  DA VERIFICARE (pesare una POLLEN)
const NECTAR_MASS := 0.055        # kg  DA VERIFICARE

var info: Dictionary = {}
var tile_top := 0.015
var modello: Node3D
var hive_rossa: Node3D
var hive_blu: Node3D
var pollen_scene: PackedScene
var nectar_scene := {}
var elementi: Array[RigidBody3D] = []   # POLLEN e NECTAR sul campo
var hives := {}                          # "rossa"/"blu" -> Hive
var mat_foam: PhysicsMaterial
var mat_wall: PhysicsMaterial


func _ready() -> void:
	var f := FileAccess.open("res://assets/models/campo_info.json", FileAccess.READ)
	if f:
		info = JSON.parse_string(f.get_as_text())
		tile_top = info.get("tile_top", tile_top)
	mat_foam = PhysicsMaterial.new()
	mat_foam.friction = 0.9
	mat_foam.bounce = 0.05
	mat_wall = PhysicsMaterial.new()
	mat_wall.friction = 0.3
	mat_wall.bounce = 0.25

	if ResourceLoader.exists("res://assets/models/campo_biobuzz.glb"):
		modello = load("res://assets/models/campo_biobuzz.glb").instantiate()
		add_child(modello)
		_prepara_modello(modello)
	else:
		push_warning("campo_biobuzz.glb mancante: campo semplificato")
		_campo_semplice()

	if ResourceLoader.exists("res://assets/models/pollen.glb"):
		pollen_scene = load("res://assets/models/pollen.glb")
	for c in ["rosso", "blu"]:
		var p := "res://assets/models/nectar_%s.glb" % c
		if ResourceLoader.exists(p):
			nectar_scene[c] = load(p)

	_collisioni()
	_crea_hive()


func _crea_hive() -> void:
	if modello == null or not info.has("celle"):
		return
	for coppia in [["rossa", "HiveRossa", "HIVE_ROSSA"], ["blu", "HiveBlu", "HIVE_BLU"]]:
		var n := modello.find_child(coppia[1], true, false) as Node3D
		if n == null or not info["celle"].has(coppia[2]):
			continue
		var h := Hive.new()
		h.name = "Hive_" + coppia[0]
		add_child(h)
		h.configura(n, coppia[0], info["celle"][coppia[2]])
		hives[coppia[0]] = h


func reset_hive() -> void:
	for h in hives.values():
		h.reset()


func _prepara_modello(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var nome := String(mi.name)
		if nome.begins_with("Nastri") or nome.begins_with("Piastrelle"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# materiali trasparenti (policarbonato): niente ombre "piene"
		for s in mi.get_surface_override_material_count():
			var m := mi.mesh.surface_get_material(s)
			if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				var bm := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				bm.shadow_to_opacity = false
				mi.set_surface_override_material(s, bm)
	hive_rossa = root.find_child("HiveRossa", true, false)
	hive_blu = root.find_child("HiveBlu", true, false)
	for h in [hive_rossa, hive_blu]:
		if h is MeshInstance3D:
			_celle_trasparenti(h)


## Le CELL sono in policarbonato trasparente: si vedono le palline dentro da ogni angolo.
## Restano opachi solo i bordi colorati (costole rosse/blu), le fascette e la ferramenta.
func _celle_trasparenti(mi: MeshInstance3D) -> void:
	var poli := StandardMaterial3D.new()
	poli.albedo_color = Color(0.93, 0.96, 1.0, 0.16)
	poli.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	poli.roughness = 0.06
	poli.metallic = 0.0
	poli.metallic_specular = 0.7
	poli.cull_mode = BaseMaterial3D.CULL_DISABLED
	poli.clearcoat_enabled = true
	poli.clearcoat = 0.6
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
		if m == null:
			continue
		var c := m.albedo_color
		var sat := maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
		if sat < 0.2 and m.metallic < 0.5 and c.v > 0.3:
			mi.set_surface_override_material(s, poli)


func _static(nome: String) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = nome
	add_child(sb)
	return sb


func _box(sb: StaticBody3D, size: Vector3, pos: Vector3, rot_y := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	cs.rotation.y = rot_y
	sb.add_child(cs)


func _collisioni() -> void:
	# Pavimento della stanza (fuori campo) e piastrelle in foam
	var pav := _static("PavimentoStanza")
	pav.physics_material_override = mat_foam
	_box(pav, Vector3(30, 0.2, 30), Vector3(0, -0.1, 0))
	var foam := _static("Piastrelle")
	foam.physics_material_override = mat_foam
	# lastra spessa (30 cm) con la superficie a tile_top: le palline non la "bucano"
	_box(foam, Vector3(FIELD_SIZE, 0.3, FIELD_SIZE), Vector3(0, tile_top - 0.15, 0))

	# Perimetro: 4 pareti (faccia interna a +-72 in)
	var h := WALL_H
	if info.has("gruppi") and info["gruppi"].has("PERIMETRO"):
		h = info["gruppi"]["PERIMETRO"]["max"][1]
	var per := _static("Perimetro")
	per.physics_material_override = mat_wall
	per.add_to_group("muro")
	var t := 0.06
	for s in [-1.0, 1.0]:
		_box(per, Vector3(FIELD_SIZE + 2 * t, h, t), Vector3(0, h / 2.0, s * (HALF + t / 2.0)))
		_box(per, Vector3(t, h, FIELD_SIZE + 2 * t), Vector3(s * (HALF + t / 2.0), h / 2.0, 0))

	# Elementi di campo: forme dalle mesh decimate
	if modello:
		for nome in ["HiveTelaio", "HiveRossa", "HiveBlu", "FlowerEN", "FlowerES", "FlowerON", "FlowerOS", "Vassoi"]:
			var node := modello.find_child(nome, true, false)
			if node == null:
				continue
			for mi in _mesh_instances(node):
				var sb: PhysicsBody3D
				if nome.begins_with("Hive") and nome != "HiveTelaio":
					# le HIVE ruotano: corpo "animabile" che spinge davvero le palline
					var ab := AnimatableBody3D.new()
					ab.sync_to_physics = true
					sb = ab
				else:
					sb = StaticBody3D.new()
				sb.name = "Col_" + nome
				sb.set("physics_material_override", mat_wall)
				mi.add_child(sb)
				var cs := CollisionShape3D.new()
				var shape := mi.mesh.create_trimesh_shape()
				shape.backface_collision = true
				cs.shape = shape
				sb.add_child(cs)


func _mesh_instances(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.find_children("*", "MeshInstance3D", true, false):
		out.append(c)
	return out


func _campo_semplice() -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(FIELD_SIZE, tile_top, FIELD_SIZE)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.31, 0.33)
	m.roughness = 0.95
	mi.material_override = m
	mi.position.y = tile_top / 2.0
	add_child(mi)


# ------------------------------------------------------------------ POLLEN / NECTAR

func crea_pollen(pos: Vector3) -> RigidBody3D:
	return _crea_palla(pos, POLLEN_D / 2.0, POLLEN_MASS, pollen_scene, Color(1.0, 0.86, 0.15), "pollen")


func crea_nectar(pos: Vector3, colore: String) -> RigidBody3D:
	var c := Color(0.85, 0.1, 0.1) if colore == "rosso" else Color(0.1, 0.3, 0.9)
	var rb := _crea_palla(pos, NECTAR_D / 2.0, NECTAR_MASS, nectar_scene.get(colore), c, "nectar")
	rb.set_meta("colore", colore)
	return rb


func _crea_palla(pos: Vector3, r: float, m: float, scena: PackedScene, col: Color, gruppo: String) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = m
	rb.add_to_group(gruppo)
	rb.add_to_group("elemento")
	var pm := PhysicsMaterial.new()
	pm.friction = 0.55
	pm.bounce = 0.35
	pm.rough = false
	rb.physics_material_override = pm
	rb.linear_damp = 0.15
	rb.angular_damp = 1.2      # resistenza al rotolamento sul foam
	rb.continuous_cd = true
	rb.can_sleep = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = r
	cs.shape = sh
	rb.add_child(cs)
	if scena:
		var v := scena.instantiate()
		rb.add_child(v)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = 2 * r
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.45
		mi.material_override = mat
		rb.add_child(mi)
	rb.position = pos
	add_child(rb)
	elementi.append(rb)
	return rb


## Resistenza al rotolamento delle palline sul foam. Il motore fisico non la simula (una sfera che
## rotola non perde energia) e il suo smorzamento sotto ~0,12 m/s smette di agire: senza questo
## le palline scivolavano per il campo come sul ghiaccio. Solo a contatto col pavimento (in
## volo i tiri restano quelli tarati). Decelerazione = costante (foam che si schiaccia davanti
## alla palla) + proporzionale alla velocita'; sotto V_FERMA la palla si ferma nell'incavo del
## foam e il motore la mette a dormire. Le palline che rulli e Gecko stanno tirando sono escluse.
## Con questi valori: a 1 m/s fa ~1 m e si ferma in ~2,7 s; a 2 m/s ~2,3 m (tests/rotolamento_check.gd).
const ROT_COSTANTE := 0.10   # m/s^2
const ROT_VISCOSO := 0.15    # 1/s
const V_FERMA := 0.03        # m/s


func _physics_process(dt: float) -> void:
	for b in elementi:
		if not is_instance_valid(b) or b.freeze or b.sleeping:
			continue
		if Engine.get_physics_frames() - int(b.get_meta("spinta", -1000)) < 20:
			continue   # la stanno tirando i rulli o le Gecko (robot_cad.gd): niente freno
		var r: float = (b.get_child(0) as CollisionShape3D).shape.radius
		var p := b.global_position
		var suolo := tile_top if (absf(p.x) < HALF and absf(p.z) < HALF) else 0.0
		if p.y - r > suolo + 0.004:
			continue   # in volo, su un'altra palla, in una CELL o in un FLOWER
		var v := b.linear_velocity
		if absf(v.y) > 0.3:
			continue   # sta rimbalzando
		var vo := Vector2(v.x, v.z)
		var s := vo.length()
		var w := b.angular_velocity
		if s < V_FERMA:
			# la fermo una volta; i micro-movimenti del contatto li lascio al motore, che
			# cosi' puo' metterla a dormire (riscrivere la velocita' a ogni passo la terrebbe sveglia)
			if s > 0.008 or w.length() > 0.4:
				b.linear_velocity = Vector3(0, minf(v.y, 0.0), 0)
				b.angular_velocity = Vector3.ZERO
			continue
		var s2 := maxf(0.0, s - (ROT_COSTANTE + ROT_VISCOSO * s) * dt)
		vo *= s2 / s
		b.linear_velocity = Vector3(vo.x, v.y, vo.y)
		# rotolamento puro alla nuova velocita' (la rotazione non deve rilanciare la palla);
		# la trottola attorno alla verticale si smorza anche lei
		b.angular_velocity = Vector3(vo.y / r, w.y * (1.0 - 3.0 * dt), -vo.x / r)


func pulisci_elementi() -> void:
	for e in elementi:
		if is_instance_valid(e):
			e.queue_free()
	elementi.clear()


## Allestimento da manuale (sez. 10.3.1): POLLEN nei FLOWER e nei GARDEN, NECTAR nelle CELL.
## Le posizioni vengono dal CAD ufficiale. precaricate = POLLEN dei robot (esclusi).
func allestisci_partita() -> void:
	pulisci_elementi()
	for p in info.get("pollen", []):
		var v := Vector3(p[0], p[1], p[2])
		crea_pollen(v + Vector3(0, 0.001, 0))
	for p in info.get("nectar_rosso", []):
		crea_nectar(Vector3(p[0], p[1], p[2]) + Vector3(0, 0.001, 0), "rosso")
	for p in info.get("nectar_blu", []):
		crea_nectar(Vector3(p[0], p[1], p[2]) + Vector3(0, 0.001, 0), "blu")


## Punto libero sul campo per spargere POLLEN (evita HIVE, FLOWER e zona di partenza).
func punto_libero(rng: RandomNumberGenerator, r: float, evita: Array) -> Vector3:
	for _i in 500:
		var x := rng.randf_range(-HALF + 0.12, HALF - 0.12)
		var z := rng.randf_range(-HALF + 0.12, HALF - 0.12)
		var p := Vector3(x, tile_top + r + 0.002, z)
		var ok := true
		for g in ["HIVE_TELAIO", "FLOWER_EN", "FLOWER_ES", "FLOWER_ON", "FLOWER_OS"]:
			if info.has("gruppi") and info["gruppi"].has(g):
				var a: Array = info["gruppi"][g]["min"]
				var b: Array = info["gruppi"][g]["max"]
				var mnx := minf(a[0], b[0]) - 0.1
				var mxx := maxf(a[0], b[0]) + 0.1
				var mnz := minf(a[2], b[2]) - 0.1
				var mxz := maxf(a[2], b[2]) + 0.1
				if x > mnx and x < mxx and z > mnz and z < mxz:
					ok = false
					break
		if ok:
			for e in evita:
				if Vector2(x, z).distance_to(Vector2(e.x, e.z)) < 0.5:
					ok = false
					break
		if ok:
			for e in elementi:
				if is_instance_valid(e) and e.position.distance_to(p) < 2.5 * r:
					ok = false
					break
		if ok:
			return p
	return Vector3(0, tile_top + r, 0)


## Lato dell'alleanza (direzione orizzontale dal centro verso l'ALLIANCE AREA), dai nastri del CAD.
func lato_alleanza(alleanza: String) -> Vector3:
	var key := "Red" if alleanza == "rossa" else "Blue"
	var s := Vector3.ZERO
	var n := 0
	for t in info.get("nastri", []):
		var nome: String = t["nome"]
		if nome.contains(key) and (nome.contains("54in") or nome.contains("94.82in")):
			var a: Array = t["min"]
			var b: Array = t["max"]
			s += Vector3((a[0] + b[0]) / 2.0, 0, (a[2] + b[2]) / 2.0)
			n += 1
	if n == 0:
		return Vector3(-1, 0, 0) if alleanza == "rossa" else Vector3(1, 0, 0)
	s /= n
	# direzione "a scatti" verso la parete piu' vicina
	if absf(s.x) > absf(s.z):
		return Vector3(signf(s.x), 0, 0)
	return Vector3(0, 0, signf(s.z))
