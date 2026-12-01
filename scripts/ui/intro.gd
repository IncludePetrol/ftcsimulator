class_name Intro
extends CanvasLayer
## Animazione di avvio (al posto della schermata standard di Godot): nido d'ape che si accende,
## logo che entra, titolo e firma; un motore che prende i giri. Qualsiasi tasto la salta.

signal finita

const DURATA := 3.6
const ARANCIO := Color("#ffb020")
const FONDO := Color("#0e1014")

var _t := 0.0
var _fine := false
var _disegno: Control
var _logo: TextureRect
var _titolo: Label
var _sotto: Label
var _firma: Label
var _audio: AudioStreamPlayer
var _celle: Array = []


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fondo := ColorRect.new()
	fondo.color = FONDO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	_disegno = Control.new()
	_disegno.set_anchors_preset(Control.PRESET_FULL_RECT)
	_disegno.draw.connect(_disegna)
	add_child(_disegno)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2627
	# celle esagonali (nido d'ape) attorno al centro, ognuna si accende in un momento diverso
	var r := 46.0
	for q in range(-9, 10):
		for s in range(-6, 7):
			var c := Vector2(q * r * 1.5, (s + (0.5 if q % 2 != 0 else 0.0)) * r * sqrt(3.0))
			var d := c.length()
			_celle.append([c, d / 900.0 + rng.randf() * 0.25, rng.randf()])

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	centro.add_child(v)
	_logo = TextureRect.new()
	_logo.texture = load("res://icon.svg")
	_logo.custom_minimum_size = Vector2(190, 190)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.pivot_offset = Vector2(95, 95)
	v.add_child(_logo)
	_titolo = _testo("FTC SIMULATOR", 64, Color.WHITE)
	v.add_child(_titolo)
	_sotto = _testo("BIOBUZZ  ·  2026-2027", 26, ARANCIO)
	v.add_child(_sotto)
	_firma = _testo("di Andrea Parolini", 20, Color(0.7, 0.73, 0.78))
	v.add_child(_firma)
	for n in [_logo, _titolo, _sotto, _firma]:
		n.modulate.a = 0.0

	_audio = AudioStreamPlayer.new()
	_audio.stream = _suono()
	_audio.volume_db = linear_to_db(maxf(Parametri.volume, 0.001)) - 4.0
	add_child(_audio)
	_audio.play()


func _testo(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Barlow", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif"])
	f.font_weight = 700
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _esagono(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in 7:
		var a := deg_to_rad(60.0 * k)
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p


func _disegna() -> void:
	var centro := _disegno.size / 2.0
	for cel in _celle:
		var k := clampf((_t * 0.9 - cel[1]) * 2.5, 0.0, 1.0)
		if k <= 0.0:
			continue
		var spegni := clampf((_t - 2.2) / 0.9, 0.0, 1.0)
		var a: float = k * (0.10 + 0.22 * cel[2]) * (1.0 - 0.75 * spegni)
		var pts := _esagono(centro + cel[0], 44.0 * (0.85 + 0.15 * k))
		_disegno.draw_polyline(pts, Color(ARANCIO, a), 2.0, true)
		if cel[2] > 0.82 and k > 0.05:
			var pieno := _esagono(centro + cel[0], 40.0 * k)
			pieno.resize(6)
			_disegno.draw_colored_polygon(pieno, Color(ARANCIO, a * 0.35))


func _process(dt: float) -> void:
	if _fine:
		return
	_t += dt
	_disegno.queue_redraw()
	var e := func(a: float, b: float) -> float: return clampf((_t - a) / (b - a), 0.0, 1.0)
	var kl: float = e.call(0.35, 1.1)
	_logo.modulate.a = kl
	var s := 0.6 + 0.4 * (1.0 - pow(1.0 - kl, 3.0)) + 0.04 * sin(clampf(_t - 1.1, 0.0, 9.0) * 6.0) * exp(-maxf(0.0, _t - 1.1) * 3.0)
	_logo.scale = Vector2(s, s)
	_logo.rotation = (1.0 - kl) * -0.6
	_titolo.modulate.a = e.call(1.0, 1.6)
	_sotto.modulate.a = e.call(1.35, 1.9)
	_firma.modulate.a = e.call(1.8, 2.4)
	if _t > DURATA:
		_chiudi()


func _input(ev: InputEvent) -> void:
	if _fine or _t < 0.3:
		return
	if (ev is InputEventKey or ev is InputEventJoypadButton or ev is InputEventMouseButton) and ev.is_pressed():
		get_viewport().set_input_as_handled()
		_chiudi()


func _chiudi() -> void:
	_fine = true
	var tw := create_tween()
	tw.set_parallel(true)
	for c in get_children():
		if c is CanvasItem:
			tw.tween_property(c, "modulate:a", 0.0, 0.45)
	tw.tween_property(_audio, "volume_db", -40.0, 0.45)
	tw.chain().tween_callback(func(): finita.emit(); queue_free())


## Motore che prende i giri (fischio degli ingranaggi) + colpo finale quando entra il titolo.
func _suono() -> AudioStreamWAV:
	var rate := 32000
	var n := int(2.6 * rate)
	var b := PackedByteArray()
	b.resize(n * 2)
	var ph := 0.0
	var ph2 := 0.0
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / rate
		var giri := clampf(t / 1.0, 0.0, 1.0)
		giri = 1.0 - pow(1.0 - giri, 2.0)
		var f := 20.0 + 80.0 * giri
		ph = fmod(ph + f * 13.0 / rate, 1.0)
		ph2 = fmod(ph2 + f * 4.33 / rate, 1.0)
		var env := minf(1.0, t * 4.0) * clampf((2.6 - t) / 1.2, 0.0, 1.0)
		var s := (0.5 * sin(ph * TAU) + 0.3 * sin(ph2 * TAU)) * env * 0.35
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.1
		s += lp * env * 0.12
		var tc := t - 1.0
		if tc >= 0.0:
			s += 0.5 * exp(-tc * 9.0) * (sin(TAU * 70.0 * tc) + 0.4 * sin(TAU * 140.0 * tc))
		b.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = b
	return w
