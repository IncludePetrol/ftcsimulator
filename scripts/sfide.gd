class_name Sfide
extends Node
## Sfide (BRIEF sez. 10): guida libera, raccolta 2:00, percorso a porte, partita.
## Coordinate "alleanza": u = verso il campo avversario, v = laterale. Per l'alleanza
## blu il percorso e' ruotato di 180 gradi.

signal messaggio(titolo: String, testo: String, sotto: String)
signal testo(pos: Vector3, t: String, cattivo: bool)
signal vibra(ms: int, forza: float)

const TEMPO_TELEOP := 120.0
const PALLINE_LIBERA := 12
const PALLINE_RACCOLTA := 16

# Percorso pensato attorno agli elementi reali BIOBUZZ (alleanza rossa: robot su -X).
# HIVE: |x| < 0,63 e |z| < 0,50.  FLOWER vicino alle pareti.
# Ogni porta: [punto A, punto B] (coni) in coordinate (x, z) per l'alleanza rossa.
const PORTE := [
	[Vector2(-0.95, -0.62), Vector2(-0.95, -1.28)],
	[Vector2(0.90, -0.72), Vector2(0.90, -1.38)],
	[Vector2(0.86, 0.05), Vector2(1.50, 0.05)],
	[Vector2(0.0, 0.72), Vector2(0.0, 1.38)],
]
const PARCHEGGIO := Rect2(-1.42, 0.83, 0.62, 0.62)   # x, z, larghezza, profondita'

var id := "libera"
var _fermo_t := 0.0
var _avviso_porte := false
var campo: Campo
var robot: Robot
var logica: DriveLogic
var alleanza := "rossa"

var tempo := 0.0
var in_corso := false
var finita := false
var punti_raccolta := 0
var penalita := 0
var porta_succ := 0
var fase := ""                  # partita: "TELEOP" (l'autonomo non si gioca)
var punteggio := Punteggio.new()
var ultimo_punteggio := {}
var _conta_punti := 0
var _nectar_fuori := {"rosso": [], "blu": []}   # NECTAR in ALLIANCE AREA (li entra il giocatore umano)
var _ultimo_minuto := false
var _collegato := false
var coni: Array[RigidBody3D] = []
var _porte_mondo: Array = []
var _porte_nodi: Array[Node3D] = []
var _parcheggio_nodo: Node3D
var _prev_pos := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _scarico_t := 0.0


func descrizione() -> String:
	match id:
		"raccolta":
			return "Hai 2 minuti, come il TeleOp: raccogli piu' POLLEN che puoi. Il tempo parte quando muovi il robot."
		"percorso":
			return "Passa nelle 4 porte in ordine (quella verde) e parcheggia nel riquadro giallo. Ogni cono toccato vale +2 s."
		"tutorial":
			return ""
		"partita":
			return "Come in gara, solo TeleOp: 2:00 a partire dal primo movimento. Accendi il volano (quadrato/X) e tira (R1): la POLLEN esce dal RETRO del robot. Metti il retro verso il lato aperto della CELL in alto della tua HIVE, a ~1 m: con abbastanza peso la HIVE si ribalta (+20)."
	return "Gira per il campo senza tempo. Ci sono POLLEN da raccogliere con il pick up."


func _flip(p: Vector2) -> Vector2:
	return p if alleanza == "rossa" else -p


func avvia(nuovo_id: String) -> void:
	id = nuovo_id
	_fermo_t = 0.0
	_avviso_porte = false
	tempo = 0.0
	in_corso = false
	finita = false
	punti_raccolta = 0
	penalita = 0
	porta_succ = 0
	fase = ""
	_scarico_t = 0.0
	campo.pulisci_elementi()
	for c in coni:
		if is_instance_valid(c):
			c.queue_free()
	coni.clear()
	for n in _porte_nodi:
		n.queue_free()
	_porte_nodi.clear()
	_porte_mondo.clear()
	if _parcheggio_nodo:
		_parcheggio_nodo.queue_free()
		_parcheggio_nodo = null
	robot.bloccato = false
	punteggio.reset()
	ultimo_punteggio = {}
	_ultimo_minuto = false
	_nectar_fuori = {"rosso": [], "blu": []}
	campo.reset_hive()
	if not _collegato:
		_collegato = true
		for h in campo.hives.values():
			h.ribaltata.connect(_on_tip)
	var start := posizione_partenza()
	match id:
		"libera", "raccolta":
			_rng.seed = 7 if id == "raccolta" else 3
			var n := PALLINE_RACCOLTA if id == "raccolta" else PALLINE_LIBERA
			for i in n:
				campo.crea_pollen(campo.punto_libero(_rng, Campo.POLLEN_D / 2.0, [start.origin]))
		"percorso":
			_costruisci_percorso()
		"partita":
			for p in campo.info.get("pollen", []):
				var v := Vector3(p[0], p[1], p[2])
				if absf(v.x) < Campo.HALF and absf(v.z) < Campo.HALF:
					campo.crea_pollen(v + Vector3(0, 0.002, 0))
			for c in ["rosso", "blu"]:
				for p in campo.info.get("nectar_" + c, []):
					var nb := campo.crea_nectar(Vector3(p[0], p[1], p[2]) + Vector3(0, 0.002, 0), c)
					if absf(p[0]) > Campo.HALF or absf(p[2]) > Campo.HALF:
						_nectar_fuori[c].append(nb)   # 5 per alleanza nella ALLIANCE AREA
			robot.pollen_dentro = 4     # 4 POLLEN precaricate (manuale 10.3.1)
			# solo TeleOp manuale (l'autonomo non si fa): il tempo parte quando muovi il robot
			fase = "TELEOP"
	_prev_pos = start.origin


## Zona di partenza: contro la parete della propria alleanza, rivolto verso il centro.
## Di norma al centro della parete; nel tutorial e nel percorso dentro la LOADING ZONE
## (la "home" dell'alleanza, il riquadro di nastro vicino alla parete).
func posizione_partenza(sfida: String = id) -> Transform3D:
	var d := campo.lato_alleanza(alleanza)
	# a contatto con la parete (serve per LEAVE): il retro del robot e' a +0,2175 m dal centro
	var pos := d * (Campo.HALF - 0.2175 - 0.003)
	if sfida in ["tutorial", "percorso"]:
		var c := zona_scarico().get_center()
		var lungo_parete := Vector3(absf(d.z), 0, absf(d.x))   # direzione parallela alla parete
		pos += lungo_parete * lungo_parete.dot(Vector3(c.x, 0, c.y))
	pos.y = campo.tile_top + 0.002
	var guarda := -d   # avanti del robot (-Z locale) verso il centro
	var b := Basis.looking_at(guarda, Vector3.UP)
	return Transform3D(b, pos)


## LOADING ZONE della propria alleanza (dai nastri del CAD): zona di scarico POLLEN.
func zona_scarico() -> Rect2:
	# rossa: x in [-1,83 ; -1,50], z in [-1,17 ; -0,62]   blu: simmetrica
	var r := Rect2(-Campo.HALF, -1.17, 0.33, 0.55)
	if alleanza == "blu":
		r = Rect2(Campo.HALF - 0.33, 0.62, 0.33, 0.55)
	return r


func _materiale(c: Color, emiss := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	if emiss > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emiss
	return m


func _cono(p: Vector2) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = 0.07
	rb.add_to_group("cono")
	rb.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = 0.1
	rb.physics_material_override = pm
	var h := 0.19
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.055
	cm.height = h
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position.y = h / 2.0 + 0.008
	mi.material_override = _materiale(Color(1.0, 0.42, 0.05))
	rb.add_child(mi)
	# fascia bianca riflettente
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.031
	bm.bottom_radius = 0.037
	bm.height = 0.035
	band.mesh = bm
	band.position.y = 0.11
	band.material_override = _materiale(Color(0.95, 0.95, 0.95))
	rb.add_child(band)
	var base := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.13, 0.008, 0.13)
	base.mesh = bx
	base.position.y = 0.004
	base.material_override = _materiale(Color(0.95, 0.38, 0.04))
	rb.add_child(base)
	var cs := CollisionShape3D.new()
	cs.shape = cm.create_convex_shape()
	cs.position = mi.position
	rb.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bx.size
	cs2.shape = bs
	cs2.position = base.position
	rb.add_child(cs2)
	rb.position = Vector3(p.x, campo.tile_top + 0.001, p.y)
	rb.set_meta("casa", rb.position)
	rb.set_meta("caduto", false)
	campo.add_child(rb)
	coni.append(rb)
	return rb


func _costruisci_percorso() -> void:
	for i in PORTE.size():
		var a := _flip(PORTE[i][0])
		var b := _flip(PORTE[i][1])
		_cono(a)
		_cono(b)
		_porte_mondo.append([a, b])
		# numero e segno della porta (si colora di verde quando e' la prossima)
		var n := Node3D.new()
		var lbl := Label3D.new()
		lbl.text = str(i + 1)
		lbl.font_size = 96
		lbl.pixel_size = 0.0025
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.outline_size = 18
		lbl.position = Vector3(0, 0.42, 0)
		lbl.name = "Numero"
		n.add_child(lbl)
		var line := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(a.distance_to(b) - 0.1, 0.002, 0.03)
		line.mesh = lm
		line.name = "Linea"
		line.material_override = _materiale(Color(0.2, 0.9, 0.3), 0.6)
		n.add_child(line)
		var mid := (a + b) / 2.0
		n.position = Vector3(mid.x, campo.tile_top + 0.001, mid.y)
		n.rotation.y = -atan2(b.y - a.y, b.x - a.x)
		campo.add_child(n)
		_porte_nodi.append(n)
	# parcheggio: nastro giallo
	_parcheggio_nodo = Node3D.new()
	var r := PARCHEGGIO
	var c := _flip(r.get_center())
	_parcheggio_nodo.position = Vector3(c.x, campo.tile_top + 0.0008, c.y)
	var giallo := _materiale(Color(0.96, 0.82, 0.18), 0.15)
	var t := 0.05
	for s in [-1.0, 1.0]:
		var m1 := MeshInstance3D.new()
		var b1 := BoxMesh.new()
		b1.size = Vector3(r.size.x, 0.0015, t)
		m1.mesh = b1
		m1.position = Vector3(0, 0, s * (r.size.y / 2.0 - t / 2.0))
		m1.material_override = giallo
		_parcheggio_nodo.add_child(m1)
		var m2 := MeshInstance3D.new()
		var b2 := BoxMesh.new()
		b2.size = Vector3(t, 0.0015, r.size.y)
		m2.mesh = b2
		m2.position = Vector3(s * (r.size.x / 2.0 - t / 2.0), 0, 0)
		m2.material_override = giallo
		_parcheggio_nodo.add_child(m2)
	campo.add_child(_parcheggio_nodo)
	_aggiorna_porte()


func _aggiorna_porte() -> void:
	for i in _porte_nodi.size():
		var n := _porte_nodi[i]
		var lbl: Label3D = n.get_node("Numero")
		var linea: MeshInstance3D = n.get_node("Linea")
		var prossima := i == porta_succ
		var fatta := i < porta_succ
		lbl.modulate = Color(0.25, 1, 0.35) if prossima else (Color(0.6, 0.6, 0.6, 0.5) if fatta else Color(1, 1, 1, 0.85))
		linea.visible = prossima


static func _seg_x(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2) -> bool:
	var d := (p2.x - p1.x) * (p4.y - p3.y) - (p2.y - p1.y) * (p4.x - p3.x)
	if absf(d) < 1e-9:
		return false
	var t := ((p3.x - p1.x) * (p4.y - p3.y) - (p3.y - p1.y) * (p4.x - p3.x)) / d
	var u := ((p3.x - p1.x) * (p2.y - p1.y) - (p3.y - p1.y) * (p2.x - p1.x)) / d
	return t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0


func _on_tip(colore: String) -> void:
	var f := "auto" if fase == "AUTO" else "teleop"
	punteggio.tip[colore][f] += 1
	var h: Hive = campo.hives[colore]
	testo.emit(h.nodo.global_position, "HIVE TIP! +%d" % Punteggio.P_TIP, false)
	vibra.emit(200, 0.5)
	# a ogni TIP l'alleanza puo' entrare uno dei 5 NECTAR della ALLIANCE AREA
	if id == "partita":
		_entra_nectar("rosso" if colore == "rossa" else "blu", 1)


func _entra_nectar(c: String, n: int) -> void:
	var al := "rossa" if c == "rosso" else "blu"
	var zona: Rect2 = Punteggio.LOADING[al]
	for i in n:
		if _nectar_fuori[c].is_empty():
			return
		var nb: RigidBody3D = _nectar_fuori[c].pop_back()
		if not is_instance_valid(nb):
			continue
		var k: int = _nectar_fuori[c].size()
		var x := zona.position.x + (0.06 if al == "rossa" else zona.size.x - 0.06)
		var z := zona.position.y + 0.08 + (k % 5) * 0.1
		nb.global_position = Vector3(x, campo.tile_top + Campo.NECTAR_D / 2.0 + 0.01, z)
		nb.linear_velocity = Vector3.ZERO
		nb.angular_velocity = Vector3.ZERO
		testo.emit(nb.global_position, "NECTAR in campo", false)


func robot_si_muove() -> bool:
	return absf(robot.power_left) > 0.01 or absf(robot.power_right) > 0.01 or logica.pickup_on


## Da chiamare a ogni passo di fisica.
func aggiorna(dt: float) -> void:
	var pos := robot.global_position
	if not in_corso and not finita and robot_si_muove():
		in_corso = true
	if in_corso and not finita:
		tempo += dt

	# scarico POLLEN nella LOADING ZONE (capacita' 4)
	if robot.capacita_pollen > 0 and robot.pollen_dentro > 0 and id != "partita":
		if zona_scarico().has_point(Vector2(pos.x, pos.z)) and robot.linear_velocity.length() < 0.05:
			_scarico_t += dt
			if _scarico_t > 0.6:
				_scarico_t = 0.0
				robot.pollen_dentro -= 1
				testo.emit(pos, "scaricata", false)
		else:
			_scarico_t = 0.0

	_conta_punti += 1
	if _conta_punti % 24 == 0:
		if id != "partita" or fase == "TELEOP":
			# PARK in TELEOP: provvisorio fino alla fine
			if not finita:
				punteggio.park_teleop[alleanza] = Punteggio.robot_in_zona(angoli_robot(), Punteggio.LOADING[alleanza])
		ultimo_punteggio = punteggio.calcola(campo)
	for h in campo.hives.values():
		h.aggiorna(dt, campo.elementi)
	match id:
		"raccolta":
			if in_corso and not finita and tempo >= TEMPO_TELEOP:
				_fine_raccolta()
		"libera":
			if not finita and in_corso and _palline_sul_campo() == 0 and punti_raccolta > 0:
				finita = true
				in_corso = false
				messaggio.emit("Campo pulito!", "tutte le POLLEN raccolte in " + Interfaccia.fmt_tempo(tempo), "Options / Start / R per ricominciare")
		"percorso":
			_aggiorna_percorso(pos)
		"partita":
			_aggiorna_partita()
	_prev_pos = pos


func _palline_sul_campo() -> int:
	var n := 0
	for e in campo.elementi:
		if is_instance_valid(e) and e.is_in_group("pollen"):
			n += 1
	return n


func pollen_raccolta() -> void:
	punti_raccolta += 1


func _fine_raccolta() -> void:
	finita = true
	in_corso = false
	tempo = TEMPO_TELEOP
	robot.bloccato = true
	var pos := Classifica.aggiungi("raccolta", Parametri.nome_pilota, punti_raccolta)
	ClassificaOnline.invia("raccolta", Parametri.nome_pilota, punti_raccolta)
	messaggio.emit("Tempo scaduto!", "%d POLLEN raccolte" % punti_raccolta + _testo_classifica(pos), "Options / Start / R per riprovare")
	vibra.emit(400, 0.8)


func _aggiorna_percorso(pos: Vector3) -> void:
	# coni toccati
	for c in coni:
		if not is_instance_valid(c) or c.get_meta("caduto"):
			continue
		var casa: Vector3 = c.get_meta("casa")
		var spostato := Vector2(c.position.x - casa.x, c.position.z - casa.z).length() > 0.02
		var inclinato := c.global_transform.basis.y.dot(Vector3.UP) < 0.95
		if spostato or inclinato:
			c.set_meta("caduto", true)
			if in_corso:
				penalita += 1
				testo.emit(c.global_position, "+2 s", true)
				vibra.emit(120, 0.6)
	# porta successiva
	if porta_succ < _porte_mondo.size() and not finita:
		var g: Array = _porte_mondo[porta_succ]
		if _seg_x(Vector2(_prev_pos.x, _prev_pos.z), Vector2(pos.x, pos.z), g[0], g[1]):
			porta_succ += 1
			testo.emit(pos, "porta %d ✓" % porta_succ, false)
			vibra.emit(60, 0.3)
			_aggiorna_porte()
	# parcheggio: basta essere fermi con il robot almeno in parte nel riquadro giallo
	var r := PARCHEGGIO
	var c := _flip(r.get_center())
	var rr := Rect2(c - r.size / 2.0, r.size)
	var dentro := Punteggio.robot_in_zona(angoli_robot(), rr)
	var fermo := robot.linear_velocity.length() < 0.06 and absf(robot.angular_velocity.y) < 0.15
	_fermo_t = _fermo_t + get_physics_process_delta_time() if (dentro and fermo) else 0.0
	if dentro and fermo and porta_succ < _porte_mondo.size() and not finita and not _avviso_porte:
		_avviso_porte = true
		testo.emit(robot.global_position, "mancano %d porte" % (_porte_mondo.size() - porta_succ), true)
	if not dentro:
		_avviso_porte = false
	if porta_succ >= _porte_mondo.size() and not finita:
		if _fermo_t > 0.3:
			finita = true
			in_corso = false
			var tot := tempo + penalita * 2.0
			var posto := Classifica.aggiungi("percorso", Parametri.nome_pilota, tot)
			ClassificaOnline.invia("percorso", Parametri.nome_pilota, tot)
			messaggio.emit("Parcheggiato!", "tempo %s + %d s di penalita' = %s" % [Interfaccia.fmt_tempo(tempo), penalita * 2, Interfaccia.fmt_tempo(tot)]
					+ _testo_classifica(posto), "Options / Start / R per riprovare")
			vibra.emit(300, 0.6)


func angoli_robot() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var xf := robot.global_transform
	var hx := robot.ingombro.x / 2.0
	var hz := robot.ingombro.z / 2.0
	for s in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
		var p := xf * Vector3(s.x, 0, s.y)
		out.append(Vector2(p.x, p.z))
	return out


func _aggiorna_partita() -> void:
	if fase == "TELEOP" and not finita and in_corso:
		if not _ultimo_minuto and tempo >= TEMPO_TELEOP - 60.0:
			_ultimo_minuto = true
			_entra_nectar("rosso", 5)
			_entra_nectar("blu", 5)
			testo.emit(robot.global_position, "Ultimo minuto: FLOWER sbloccati", false)
			vibra.emit(300, 0.6)
		if tempo >= TEMPO_TELEOP:
			finita = true
			in_corso = false
			robot.bloccato = true
			punteggio.park_teleop[alleanza] = Punteggio.robot_in_zona(angoli_robot(), Punteggio.LOADING[alleanza])
			# valutazione finale quando tutto e' fermo: la fa main dopo 2,5 s (vedi fine_partita)
			vibra.emit(400, 0.8)


func _testo_classifica(pos: int) -> String:
	var nome := Parametri.nome_pilota.strip_edges()
	if nome.is_empty():
		nome = "Pilota"
	if pos == 1:
		return "  ·  NUOVO RECORD di " + nome + "!"
	if pos > 0:
		return "  ·  %s e' %d° in classifica" % [nome, pos]
	return ""


func _tocca_parete() -> bool:
	for p in angoli_robot():
		if absf(p.x) > Campo.HALF - 0.02 or absf(p.y) > Campo.HALF - 0.02:
			return true
	return false


## Valutazione finale della partita (a elementi fermi).
func fine_partita() -> void:
	ultimo_punteggio = punteggio.calcola(campo)
	var d: Dictionary = ultimo_punteggio[alleanza]
	var altra: Dictionary = ultimo_punteggio["blu" if alleanza == "rossa" else "rossa"]
	var pos := Classifica.aggiungi("partita", Parametri.nome_pilota, d["totale"])
	ClassificaOnline.invia("partita", Parametri.nome_pilota, d["totale"])
	var esito := "VITTORIA" if d["totale"] > altra["totale"] else ("PAREGGIO" if d["totale"] == altra["totale"] else "SCONFITTA")
	messaggio.emit("Fine partita: %s" % esito,
			"%s %d - %d  ·  %d TIP  ·  %d RP" % [alleanza.to_upper(), d["totale"], altra["totale"], d["tip_n"], d["rp"]]
			+ _testo_classifica(pos),
			"R / Options per giocare ancora")


func righe_hud() -> PackedStringArray:
	var out := PackedStringArray()
	var nomi := {"tutorial": "Tutorial", "libera": "Guida libera", "raccolta": "Raccolta 2:00", "percorso": "Percorso", "partita": "Partita"}
	out.append("Sfida: " + nomi.get(id, id))
	match id:
		"raccolta":
			out.append("Tempo: " + Interfaccia.fmt_tempo(TEMPO_TELEOP - tempo))
			out.append("POLLEN raccolte: %d" % punti_raccolta)
		"libera":
			out.append("POLLEN raccolte: %d" % punti_raccolta)
			out.append("Tempo: " + Interfaccia.fmt_tempo(tempo))
		"percorso":
			out.append("Porta: %d / %d" % [mini(porta_succ + 1, 4), 4] if porta_succ < 4 else "Parcheggia nel giallo")
			out.append("Tempo: %s   +%d s" % [Interfaccia.fmt_tempo(tempo), penalita * 2])
		"partita":
			out.append("TeleOp  %s" % Interfaccia.fmt_tempo(TEMPO_TELEOP - tempo))
			out.append("POLLEN raccolte: %d" % punti_raccolta)
	var cap := robot.capacita_pollen
	out.append("Nel robot: %d%s" % [robot.pollen_dentro, (" / %d" % cap) if cap > 0 else ""])
	out.append("Velocita': %.2f m/s" % absf(robot.velocita_avanti()))
	return out


func tempo_hub() -> String:
	if id == "partita":
		return "TeleOp " + Interfaccia.fmt_tempo(TEMPO_TELEOP - tempo)
	if id == "raccolta":
		return "TeleOp " + Interfaccia.fmt_tempo(TEMPO_TELEOP - tempo)
	return "TeleOp " + Interfaccia.fmt_tempo(tempo)
