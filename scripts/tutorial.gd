class_name Tutorial
extends CanvasLayer
## Tutorial guidato: un passo alla volta, si va avanti quando hai fatto la cosa richiesta.
## [start] (Options / Menu / + / R) salta il passo; Esc apre il menu (da li' si torna al menu
## principale).

signal finito

const ARANCIO := Color("#ffb020")

var main: Node
var ui: Interfaccia
var attivo := false
var _i := -1
var _passi: Array = []
var _st := {}
var _fatto_t := -1.0
var _pannello: PanelContainer
var _num: Label
var _tit: Label
var _txt: Label
var _stato: Label
var _barra: ProgressBar
var _aiuto: Label


func _ready() -> void:
	layer = 12
	_pannello = ui._pannello(Color(0.05, 0.055, 0.065, 0.93))
	_pannello.theme = Stile.tema()
	var sb := _pannello.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	sb.border_width_left = 4
	sb.border_color = ARANCIO
	_pannello.add_theme_stylebox_override("panel", sb)
	_pannello.anchor_left = 0.5
	_pannello.anchor_right = 0.5
	_pannello.offset_left = -350
	_pannello.offset_right = 350
	_pannello.offset_top = 58
	add_child(_pannello)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_pannello.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	_num = ui._label("", 14, null, Color(0.6, 0.64, 0.7))
	h.add_child(_num)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	_barra = ProgressBar.new()
	_barra.custom_minimum_size = Vector2(220, 10)
	_barra.show_percentage = false
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(1, 1, 1, 0.1)
	var pieno := StyleBoxFlat.new()
	pieno.bg_color = ARANCIO
	_barra.add_theme_stylebox_override("background", fondo)
	_barra.add_theme_stylebox_override("fill", pieno)
	h.add_child(_barra)
	_tit = ui._label("", 26, Stile.titolo, ARANCIO)
	v.add_child(_tit)
	_txt = ui._label("", 18)
	_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_txt.custom_minimum_size = Vector2(670, 0)
	v.add_child(_txt)
	_stato = ui._label("", 16, null, Color(0.55, 0.85, 0.55))
	_stato.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_stato)
	_aiuto = ui._label("", 13, null, Color(0.5, 0.54, 0.6))
	v.add_child(_aiuto)
	visible = false
	_passi = [
		{"t": "Benvenuto!", "x": "Questo è lo StarterBot goBILDA sul campo BIOBUZZ. Lo vedi dal posto del pilota, come in gara: la testa segue il robot da sola. I comandi sono gli stessi del codice del robot vero.\n\nPremi {start} per cominciare.", "info": true},
		{"t": "Avanti e indietro", "x": "Spingi lo stick SX in avanti ({w}). Il robot non scatta: la velocità sale piano in 2 secondi (la rampa che protegge la catena). Percorri un metro.", "ok": _ok_distanza},
		{"t": "Curva", "x": "Mentre vai avanti sposta lo stick SX anche di lato ({ad}): il robot curva. Fai una curva di almeno 60°.", "ok": _ok_curva},
		{"t": "Rotazione sul posto", "x": "Ora fermati e ruota sul posto con lo stick DX ({frecce}). Funziona anche lo stick SX spinto solo di lato. Fai mezzo giro.", "ok": _ok_rotazione},
		{"t": "Modalità SLOW", "x": "Tieni premuto {l2} e guida: modalità SLOW al 30 %, per le manovre di precisione vicino alla HIVE. Il colore del Driver Hub diventa blu.", "ok": _ok_slow},
		{"t": "Modalità FAST", "x": "Tieni premuto {r2}: FAST al 100 %. Più veloce, ma anche più difficile da fermare. Supera 1 m/s.", "ok": _ok_fast},
		{"t": "Raccogli le POLLEN", "x": "Ti ho messo 3 POLLEN gialle davanti. Accendi il pick up con {pickup} e passaci sopra con la bocca del robot. Raccoglile tutte e 3.", "ok": _ok_raccolta, "prep": _prep_raccolta},
		{"t": "Ruote Gecko laterali", "x": "Le due ruote Gecko agli angoli prendono le palline che arrivano di lato. Accendile e spegnile con {gecko}: accendile ora.", "ok": _ok_gecko},
		{"t": "Il lanciatore", "x": "Accendi il volano con {volano}: quando è pronto tieni {tira} e la POLLEN esce dal RETRO del robot, quasi in verticale.", "ok": _ok_lancio, "prep": _prep_carica},
		{"t": "Segna nella HIVE", "x": "Ora fai canestro: metti il RETRO del robot verso il lato aperto della CELL in alto della tua HIVE, a circa 1 m, e tira. La linea di mira ({mirino}) ti aiuta. Con abbastanza peso la HIVE si ribalta (+20 punti).", "ok": _ok_hive, "prep": _prep_carica},
		{"t": "Sei pronto!", "x": "Hai imparato tutto. Nel menu principale prova le sfide: Raccolta, Percorso e la Partita con il punteggio vero, e scala la classifica online.\n\nPremi {start} per tornare al menu.", "info": true},
	]


func avvia() -> void:
	attivo = true
	visible = true
	_i = -1
	_prossimo()


func ferma() -> void:
	attivo = false
	visible = false


## Tasto [start]: salta il passo (o va avanti nei passi informativi)
func avanti() -> void:
	if not attivo:
		return
	if _i >= _passi.size() - 1:
		ferma()
		finito.emit()
		return
	_prossimo()


func _prossimo() -> void:
	_i += 1
	_fatto_t = -1.0
	var r: Robot = main.robot
	_st = {"pos": r.global_position, "yaw": r.global_rotation.y, "yaw_acc": 0.0, "t": 0.0,
			"pollen": r.pollen_dentro, "lanci": main.lanci, "hive": _in_cella()}
	var p: Dictionary = _passi[_i]
	if p.has("prep"):
		(p["prep"] as Callable).call()
		_st["pollen"] = r.pollen_dentro
	_num.text = "TUTORIAL  ·  passo %d di %d" % [_i + 1, _passi.size()]
	_barra.value = 100.0 * _i / (_passi.size() - 1)
	_tit.text = p["t"]
	_txt.text = _sostituisci(p["x"])
	_stato.add_theme_color_override("font_color", Color(0.6, 0.64, 0.7))
	_stato.text = ""
	_aiuto.text = ("%s = avanti" if p.get("info", false) else "%s = salta questo passo") % _e("start") + "   ·   %s = menu (esci dal tutorial)" % _e("menu")


func _e(a: String) -> String:
	return ui.input_reader.etichetta(a) if ui.input_reader else a


func _sostituisci(s: String) -> String:
	var ir: InputReader = ui.input_reader
	var tast: bool = ir == null or ir.device < 0
	var t := func(a: String, d: String) -> String: return ir.etichetta_tasto(a) if ir else d
	var m := {
		"{start}": _e("start"), "{pickup}": _e("pickup"), "{gecko}": _e("gecko"), "{volano}": _e("volano"),
		"{tira}": _e("tira"), "{l2}": _e("l2"), "{r2}": _e("r2"),
		"{w}": t.call("avanti", "W") if tast else "stick SX ↑",
		"{ad}": t.call("sx_x", "A / D") if tast else "stick SX ↔",
		"{frecce}": t.call("dx_x", "← / →") if tast else "stick DX ↔",
		"{mirino}": _e("mirino"),
	}
	for k in m:
		s = s.replace(k, m[k])
	return s


func aggiorna(dt: float) -> void:
	if not attivo or _i < 0:
		return
	var p: Dictionary = _passi[_i]
	var r: Robot = main.robot
	var yaw := r.global_rotation.y
	var dy := wrapf(yaw - _st["yaw"], -PI, PI)
	_st["yaw"] = yaw
	_st["dyaw"] = dy
	_st["t"] += dt
	if p.get("info", false):
		return
	if _fatto_t >= 0.0:
		_fatto_t += dt
		if _fatto_t > 1.4:
			_prossimo()
		return
	if (p["ok"] as Callable).call(dt):
		_fatto_t = 0.0
		_stato.add_theme_color_override("font_color", Color(0.45, 0.9, 0.45))
		_stato.text = "✓  Fatto!"
		ui.input_reader.vibra(120, 0.4)


# --- condizioni dei passi ---------------------------------------------------------

func _ok_distanza(_dt: float) -> bool:
	var d: Vector3 = main.robot.global_position - _st["pos"]
	d.y = 0
	_stato.text = "%.1f / 1,0 m" % d.length()
	return d.length() >= 1.0


func _ok_curva(_dt: float) -> bool:
	if main.logica.stato == DriveLogic.STATO_CURVA and absf(main.robot.velocita_avanti()) > 0.1:
		_st["yaw_acc"] += absf(_st["dyaw"])
	_stato.text = "curva: %d° / 60°" % int(rad_to_deg(_st["yaw_acc"]))
	return _st["yaw_acc"] >= deg_to_rad(60.0)


func _ok_rotazione(_dt: float) -> bool:
	if main.logica.stato == DriveLogic.STATO_ROTAZIONE:
		_st["yaw_acc"] += absf(_st["dyaw"])
	_stato.text = "rotazione: %d° / 180°" % int(rad_to_deg(_st["yaw_acc"]))
	return _st["yaw_acc"] >= PI


func _ok_slow(dt: float) -> bool:
	if main.logica.mode == DriveLogic.Mode.SLOW and absf(main.robot.velocita_avanti()) + absf(main.robot.angular_velocity.y) * 0.2 > 0.05:
		_st["slow"] = _st.get("slow", 0.0) + dt
	_stato.text = "guida in SLOW: %.1f / 2,0 s" % _st.get("slow", 0.0)
	return _st.get("slow", 0.0) >= 2.0


func _ok_fast(_dt: float) -> bool:
	var v := absf(main.robot.velocita_avanti())
	_st["vmax"] = maxf(_st.get("vmax", 0.0), v)
	_stato.text = "velocità massima: %.2f / 1,00 m/s" % _st["vmax"]
	return main.logica.mode == DriveLogic.Mode.FAST and v > 1.0


func _prep_raccolta() -> void:
	var r: Robot = main.robot
	r.pollen_dentro = 0
	var avanti := -r.global_transform.basis.z
	avanti.y = 0
	avanti = avanti.normalized()
	for k in 3:
		var p: Vector3 = r.global_position + avanti * (0.7 + 0.25 * k)
		p.x = clampf(p.x, -Campo.HALF + 0.1, Campo.HALF - 0.1)
		p.z = clampf(p.z, -Campo.HALF + 0.1, Campo.HALF - 0.1)
		main.campo.crea_pollen(Vector3(p.x, main.campo.tile_top + 0.04, p.z))


func _ok_raccolta(_dt: float) -> bool:
	var n: int = main.robot.pollen_dentro - _st["pollen"]
	_stato.text = "POLLEN nel robot: %d / 3" % maxi(0, n)
	return n >= 3


func _ok_gecko(_dt: float) -> bool:
	return main.robot.gecko_on


func _prep_carica() -> void:
	main.robot.pollen_dentro = maxi(main.robot.pollen_dentro, 4)


func _ok_lancio(_dt: float) -> bool:
	var r: Robot = main.robot
	if not r.volano_on:
		_stato.text = "volano spento: accendilo con %s" % _e("volano")
	elif r.volano < 0.9:
		_stato.text = "il volano prende i giri... %d %%" % roundi(r.volano * 100.0)
	else:
		_stato.text = "volano PRONTO: tieni %s per tirare" % _e("tira")
	return main.lanci > _st["lanci"]


func _in_cella() -> int:
	var h: Hive = main.campo.hives.get(Parametri.alleanza)
	if h == null:
		return 0
	return h.elementi_in_cella_su(main.campo.elementi).size()


func _ok_hive(_dt: float) -> bool:
	if main.robot.pollen_dentro == 0:
		main.robot.pollen_dentro = 4      # ricarica, cosi' si puo' riprovare
		main.ui.mostra_avviso("Ricaricato: 4 POLLEN", 1.5)
	var h: Hive = main.campo.hives.get(Parametri.alleanza)
	var n := _in_cella()
	_stato.text = "POLLEN nella CELL: %d" % maxi(0, n - _st["hive"])
	return n > _st["hive"] or (h and h.in_movimento())
