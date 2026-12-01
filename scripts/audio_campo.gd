class_name AudioCampo
extends Node3D
## Suoni del campo e delle palline, sintetizzati all'avvio (nessun file audio esterno).
##  - colpi delle POLLEN/NECTAR: sul foam (tonfo sordo), sulle pareti in policarbonato (toc
##    con risonanza del pannello), sui FLOWER (tubo cavo), sul robot (alluminio), tra palline;
##    sono suoni 3D: si sentono dal punto in cui avvengono, dal posto del pilota;
##  - HIVE che si ribalta: scricchiolio della cerniera + colpo sugli smorzatori;
##  - partita: sirena di inizio, campanella dell'ultimo minuto, sirena di fine;
##  - tutto passa nel bus "Palestra" con un po' di riverbero (il campo sta in una palestra).

var campo: Campo
var sfide: Sfide
var robot: Robot

const RATE := 32000
const VOCI := 12
var _suoni := {}
var _voci: Array[AudioStreamPlayer3D] = []
var _voce := 0
var _sirena: AudioStreamPlayer
var _prev_v := {}
var _attesa := {}
var _hive_mov := {}
var _stato_partita := {"in_corso": false, "minuto": false, "finita": false}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_crea_bus()
	_suoni["pavimento"] = _colpo(0.10, [[150.0, 45.0, 0.7], [310.0, 70.0, 0.25]], 0.5, 1800.0, 60.0)
	_suoni["muro"] = _colpo(0.28, [[320.0, 16.0, 0.55], [780.0, 28.0, 0.35], [1460.0, 45.0, 0.22]], 0.6, 6000.0, 300.0)
	_suoni["fiore"] = _colpo(0.32, [[560.0, 13.0, 0.5], [1290.0, 22.0, 0.35], [2210.0, 34.0, 0.2]], 0.45, 7000.0, 350.0)
	_suoni["robot"] = _colpo(0.22, [[950.0, 24.0, 0.4], [2470.0, 34.0, 0.3], [4100.0, 50.0, 0.18]], 0.6, 8000.0, 400.0)
	_suoni["palla"] = _colpo(0.06, [[2300.0, 110.0, 0.4], [3900.0, 150.0, 0.25]], 0.5, 9000.0, 500.0)
	_suoni["hive"] = _hive_tip()
	_suoni["inizio"] = _corno()
	_suoni["minuto"] = _campanella()
	_suoni["fine"] = _buzzer()
	for i in VOCI:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Palestra"
		p.unit_size = 3.0
		p.max_distance = 30.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_voci.append(p)
	_sirena = AudioStreamPlayer.new()
	_sirena.bus = "Palestra"
	add_child(_sirena)


func _crea_bus() -> void:
	if AudioServer.get_bus_index("Palestra") >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Palestra")
	AudioServer.set_bus_send(i, "Master")
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.55
	rv.damping = 0.6
	rv.wet = 0.12
	rv.dry = 1.0
	rv.predelay_msec = 25.0
	AudioServer.add_bus_effect(i, rv)


# ------------------------------------------------------------------ sintesi

func _wav(dati: PackedFloat32Array) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(dati.size() * 2)
	for i in dati.size():
		b.encode_s16(i * 2, int(clampf(dati[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = b
	return w


## Colpo: modi risonanti [freq, smorzamento, ampiezza] + click di rumore filtrato.
func _colpo(durata: float, modi: Array, click: float, fc_click: float, sm_click: float) -> AudioStreamWAV:
	var n := int(durata * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	var a := clampf(TAU * fc_click / RATE, 0.0, 1.0)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for m in modi:
			s += m[2] * sin(TAU * m[0] * t) * exp(-t * m[1])
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * a
		s += click * lp * exp(-t * sm_click)
		s *= minf(1.0, t * RATE / 24.0)     # attacco di ~0,7 ms (niente "clic" digitali)
		d[i] = s * 0.8
	return _wav(d)


func _hive_tip() -> AudioStreamWAV:
	var n := int(1.3 * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		if t < 0.95:
			# scricchiolio: impulsi irregolari che rallentano/accelerano (attrito della cerniera)
			var f := 38.0 + 25.0 * sin(t * 7.0) + _rng.randf_range(-8.0, 8.0)
			ph += f / RATE
			var imp := exp(-fmod(ph, 1.0) * 40.0)
			lp += (_rng.randf_range(-1.0, 1.0) * imp - lp) * 0.25
			s += lp * 0.9 * minf(1.0, t * 6.0) * (1.0 - t / 0.95)
		var tc := t - 0.95
		if tc >= 0.0:
			s += 0.9 * exp(-tc * 18.0) * (sin(TAU * 85.0 * tc) + 0.5 * sin(TAU * 210.0 * tc))
			s += 0.4 * _rng.randf_range(-1.0, 1.0) * exp(-tc * 80.0)
		d[i] = s * 0.7
	return _wav(d)


func _corno() -> AudioStreamWAV:
	var n := int(1.4 * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t * 12.0) * clampf((1.4 - t) * 5.0, 0.0, 1.0)
		var s := 0.0
		for f in [349.2, 440.0, 523.3]:
			s += (2.0 * fmod(t * f * (1.0 + 0.003 * sin(t * 30.0)), 1.0) - 1.0)
		lp += (s / 3.0 - lp) * 0.18
		d[i] = lp * env * 0.7
	return _wav(d)


func _campanella() -> AudioStreamWAV:
	var n := int(1.6 * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in 3:
			var tk := t - k * 0.32
			if tk >= 0.0:
				s += exp(-tk * 4.0) * (sin(TAU * 1318.5 * tk) + 0.35 * sin(TAU * 2637.0 * tk) + 0.2 * sin(TAU * 3950.0 * tk))
		d[i] = s * 0.35
	return _wav(d)


func _buzzer() -> AudioStreamWAV:
	var n := int(1.6 * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t * 30.0) * clampf((1.6 - t) * 8.0, 0.0, 1.0)
		var s := signf(sin(TAU * 196.0 * t)) + 0.6 * signf(sin(TAU * 233.1 * t))
		lp += (s - lp) * 0.12
		d[i] = lp * env * 0.45
	return _wav(d)


# ------------------------------------------------------------------ riproduzione

func suona(nome: String, pos: Vector3, forza: float) -> void:
	var p := _voci[_voce]
	_voce = (_voce + 1) % VOCI
	p.stream = _suoni[nome]
	p.global_position = pos
	p.pitch_scale = _rng.randf_range(0.92, 1.08)
	p.volume_db = linear_to_db(clampf(forza, 0.05, 1.0) * Parametri.volume) + 2.0
	p.play()


func suona_2d(nome: String) -> void:
	_sirena.stream = _suoni[nome]
	_sirena.volume_db = linear_to_db(maxf(Parametri.volume, 0.001)) - 2.0
	_sirena.play()


func _physics_process(dt: float) -> void:
	if campo == null:
		return
	_controlla_palline(dt)
	for c in campo.hives:
		var h: Hive = campo.hives[c]
		var m := h.in_movimento()
		if m and not _hive_mov.get(c, false):
			suona("hive", h.nodo.global_position, 1.0)
		_hive_mov[c] = m
	if sfide:
		if sfide.in_corso and not _stato_partita["in_corso"] and sfide.id == "partita":
			suona_2d("inizio")
		if sfide._ultimo_minuto and not _stato_partita["minuto"]:
			suona_2d("minuto")
		if sfide.finita and not _stato_partita["finita"] and sfide.id in ["partita", "raccolta"]:
			suona_2d("fine")
		_stato_partita = {"in_corso": sfide.in_corso, "minuto": sfide._ultimo_minuto, "finita": sfide.finita}


## Un colpo = cambio brusco di velocita' in un passo; la superficie si capisce da dove e'
## la pallina e da come e' cambiata la velocita'.
func _controlla_palline(dt: float) -> void:
	var tt := campo.tile_top
	var vivi := {}
	for e in campo.elementi:
		if not is_instance_valid(e) or e.freeze:
			continue
		var id := e.get_instance_id()
		vivi[id] = true
		var v: Vector3 = e.linear_velocity
		var pv = _prev_v.get(id)
		_prev_v[id] = v
		var att: float = _attesa.get(id, 0.0) - dt
		_attesa[id] = att
		if pv == null or att > 0.0:
			continue
		var dv: Vector3 = v - pv
		var forza := dv.length()
		if forza < 0.35:
			continue
		_attesa[id] = 0.07
		var p: Vector3 = e.global_position
		var r: float = (Campo.NECTAR_D if e.is_in_group("nectar") else Campo.POLLEN_D) / 2.0
		var nome := "palla"
		if robot and (p - robot.global_position).length() < 0.33:
			nome = "robot"
		elif dv.y > 0.55 * forza and p.y < tt + r + 0.015:
			nome = "pavimento"
		elif maxf(absf(p.x), absf(p.z)) > Campo.HALF - r - 0.02 and p.y < 0.36:
			nome = "muro"
		elif _vicino_fiore(p):
			nome = "fiore"
		elif _vicino_hive(p):
			nome = "muro"
		var f := clampf(forza / 4.0, 0.0, 1.0)
		if e.is_in_group("nectar"):
			f *= 1.2
		suona(nome, p, f)
	if _prev_v.size() > vivi.size() + 20:
		for id in _prev_v.keys():
			if not vivi.has(id):
				_prev_v.erase(id)
				_attesa.erase(id)


func _vicino_fiore(p: Vector3) -> bool:
	for g in campo.info.get("fiori", {}):
		var b: Dictionary = campo.info["fiori"][g]
		if p.x > b["min"][0] - 0.1 and p.x < b["max"][0] + 0.1 and p.z > b["min"][2] - 0.1 and p.z < b["max"][2] + 0.1 and p.y < 0.65:
			return true
	return false


func _vicino_hive(p: Vector3) -> bool:
	return absf(p.x) < 0.7 and absf(p.z) < 0.7 and p.y > 0.15
