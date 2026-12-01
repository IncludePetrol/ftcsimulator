class_name Interfaccia
extends CanvasLayer
## Tutta l'interfaccia (in italiano): barra in alto, HUD, pannello Driver Hub,
## controller, messaggi, menu di pausa con sfide/alleanza/parametri/record.

signal richiesta_sfida(id: String)
signal richiesta_reset
signal richiesta_vista
signal richiesta_alleanza(alleanza: String, posizione: String)
signal menu_chiuso
signal qualita_cambiata(q: int)
signal esci
signal menu_principale

const ARANCIO := Color("#f57e25")
const SFIDE := {
	"libera": "Guida libera",
	"raccolta": "Raccolta 2:00",
	"percorso": "Percorso",
	"partita": "Partita",
}

var mono: SystemFont
var sans: Font
var titolo_font: Font
var barra_nome: Label
var hud_modo: Label
var hud_righe: Label
var hud_urti: Label
var dh_banner: Label
var dh_corpo: Label
var dh_tempo: Label
var pad: PadView
var messaggio: PanelContainer
var msg_titolo: Label
var msg_testo: Label
var msg_sotto: Label
var avviso: Label
var _avviso_t := 0.0
var menu: PanelContainer
var menu_aperto := false
var _param_inputs := {}
var _btn_sfide := {}
var _lbl_record: Label
var floats_layer: Control
var pannelli := {}            # nome -> Control
var punti_titolo: Label
var punti_grande: Label
var punti_dettaglio: Label
var _chk_pannelli := {}
var _chk_mirino: CheckBox
signal pannelli_cambiati
signal schermo_cambiato(intero: bool)
var _chk_schermo: CheckBox
var _lbl_comandi: Label
var input_reader: InputReader
var _dh_aiuto: Label
var _lbl_controller: Label
var _lbl_classifica: Label
var _lbl_online: Label
var musica: Node
var _remap_pannello: PanelContainer
var _remap_testo: Label
var _remap_coda: Array = []
var _remap_nuova := {}
var _remap_riposo := {}
var _remap_attesa := 0.0
var _drag: Control
var _drag_off := Vector2.ZERO
var _pos_default := {}


func _ready() -> void:
	layer = 10
	mono = SystemFont.new()
	mono.font_names = PackedStringArray(["JetBrains Mono", "Cascadia Mono", "Consolas", "Courier New", "monospace"])
	sans = Stile.testo
	titolo_font = Stile.titolo
	_costruisci()


# ------------------------------------------------------------------ costruzione

func _pannello(col := Color(0.05, 0.055, 0.065, 0.82), _radius := 0) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(0)   # stile squadrato
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	return p


func _label(txt := "", size := 16, font: Font = null, col := Color(0.88, 0.9, 0.92)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", font if font else sans)
	l.add_theme_color_override("font_color", col)
	return l


func _costruisci() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Stile.tema()
	add_child(root)

	# --- barra in alto ---
	var top := _pannello(Color(0.07, 0.075, 0.085, 0.9), 0)
	pannelli["barra"] = top
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 44
	root.add_child(top)
	var hb := HBoxContainer.new()
	top.add_child(hb)
	var tit := _label("FTC Simulator  ·  BIOBUZZ", 20)
	hb.add_child(tit)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	barra_nome = _label("Nessun controller: usa la tastiera (WASD, frecce, Shift, Spazio)", 15, null, Color(0.7, 0.74, 0.78))
	hb.add_child(barra_nome)
	var hint := _label("   Esc / PS = menu", 15, null, Color(0.55, 0.6, 0.65))
	hb.add_child(hint)

	# --- HUD in alto a sinistra ---
	var hud := _pannello()
	pannelli["hud"] = hud
	hud.position = Vector2(14, 58)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	var vb := VBoxContainer.new()
	hud.add_child(vb)
	hud_modo = _label("NORMALE (60%)", 22, mono, Color("#33CC33"))
	vb.add_child(hud_modo)
	hud_righe = _label("", 16)
	vb.add_child(hud_righe)

	hud_urti = _label("Urti al muro: 0", 16)
	var hu := _pannello()
	pannelli["urti"] = hu
	hu.add_child(hud_urti)
	hu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hu.position = Vector2(-14 - 380 - 180, 58)
	hu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hu)

	# --- colonna destra: Driver Hub + controller ---
	var col := root   # Driver Hub e controller sono pannelli indipendenti, trascinabili

	var dh := PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color("#0b0d10")
	dsb.border_color = Color("#23262b")
	dsb.set_border_width_all(6)
	dsb.set_corner_radius_all(6)
	dsb.content_margin_left = 16
	dsb.content_margin_right = 16
	dsb.content_margin_top = 12
	dsb.content_margin_bottom = 14
	dh.add_theme_stylebox_override("panel", dsb)
	dh.custom_minimum_size = Vector2(366, 0)
	col.add_child(dh)
	pannelli["driver_hub"] = dh
	var dv := VBoxContainer.new()
	dh.add_child(dv)
	var dtop := HBoxContainer.new()
	dv.add_child(dtop)
	dtop.add_child(_label("Guida Robot", 12, mono, Color("#7d8590")))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dtop.add_child(sp2)
	dh_tempo = _label("TeleOp", 12, mono, Color("#7d8590"))
	dtop.add_child(dh_tempo)
	dh_banner = _label("NORMALE (60%)", 21, mono, Color("#33CC33"))
	dv.add_child(dh_banner)
	dh_corpo = _label("", 14, mono, Color("#e6e6e6"))
	dv.add_child(dh_corpo)
	_dh_aiuto = _label("L2 = slow   R2 = fast", 11, mono, Color("#7d8590"))
	dv.add_child(_dh_aiuto)

	var padp := _pannello()
	padp.custom_minimum_size = Vector2(366, 0)
	col.add_child(padp)
	pannelli["controller"] = padp
	pad = PadView.new()
	pad.custom_minimum_size = Vector2(330, 204)
	pad.font = sans
	padp.add_child(pad)

	# --- punteggio BIOBUZZ (in basso a sinistra) ---
	var pp := _pannello(Color(0.05, 0.055, 0.065, 0.86))
	pp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pp.offset_left = 14
	pp.offset_bottom = -14
	root.add_child(pp)
	pannelli["punteggio"] = pp
	var pv := VBoxContainer.new()
	pp.add_child(pv)
	punti_titolo = _label("Punteggio BIOBUZZ", 14, null, Color(0.6, 0.64, 0.68))
	pv.add_child(punti_titolo)
	punti_grande = _label("", 30, mono)
	pv.add_child(punti_grande)
	punti_dettaglio = _label("", 13, mono, Color(0.85, 0.87, 0.9))
	pv.add_child(punti_dettaglio)

	# --- messaggio centrale ---
	messaggio = _pannello(Color(0.04, 0.05, 0.06, 0.88), 0)
	messaggio.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	messaggio.anchor_top = 0.42
	messaggio.anchor_bottom = 0.42
	messaggio.offset_right = -394
	messaggio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	messaggio.visible = false
	root.add_child(messaggio)
	var mv := VBoxContainer.new()
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	messaggio.add_child(mv)
	msg_titolo = _label("", 40, null, ARANCIO)
	msg_titolo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(msg_titolo)
	msg_testo = _label("", 20, null, Color.WHITE)
	msg_testo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(msg_testo)
	msg_sotto = _label("", 15, null, Color(0.6, 0.64, 0.68))
	msg_sotto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(msg_sotto)

	# --- avviso breve (in basso) ---
	avviso = _label("", 22, null, Color("#ffb27a"))
	avviso.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	avviso.offset_top = -110
	avviso.offset_bottom = -20
	avviso.offset_left = -620
	avviso.offset_right = 620
	avviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	avviso.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	avviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avviso.add_theme_color_override("font_outline_color", Color.BLACK)
	avviso.add_theme_constant_override("outline_size", 6)
	root.add_child(avviso)

	floats_layer = Control.new()
	floats_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	floats_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(floats_layer)

	_costruisci_menu(root)
	_costruisci_rimappa(root)
	applica_pannelli()
	# pannelli spostabili col mouse (posizione salvata); dopo il primo layout
	call_deferred("_imposta_trascinamento")


func _bottone(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_override("font", sans)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	return b


func _costruisci_menu(root: Control) -> void:
	# menu a tutta altezza (margine 40 px): barra fissa in alto con i comandi principali,
	# sotto il contenuto che scorre con la rotella o trascinando la barra di scorrimento
	menu = _pannello(Color(0.08, 0.085, 0.1, 0.97), 14)
	menu.anchor_left = 0.5
	menu.anchor_right = 0.5
	menu.anchor_top = 0.0
	menu.anchor_bottom = 1.0
	menu.offset_left = -470
	menu.offset_right = 470
	menu.offset_top = 40
	menu.offset_bottom = -40
	menu.visible = false
	root.add_child(menu)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	menu.add_child(mv)
	var testa := HBoxContainer.new()
	mv.add_child(testa)
	testa.add_child(_label("Menu", 30, null, ARANCIO))
	var sp0 := Control.new()
	sp0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(sp0)
	testa.add_child(_bottone("  Riprendi  ", func(): chiudi_menu()))
	testa.add_child(_bottone("Ricomincia la sfida", func(): richiesta_sfida.emit(Parametri.sfida); chiudi_menu()))
	testa.add_child(_bottone("Menu principale", func(): menu_principale.emit()))
	testa.add_child(_bottone("Esci", func(): esci.emit()))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	sc.add_child(v)

	v.add_child(_label("Sfida", 20))
	var gs := GridContainer.new()
	gs.columns = 4
	v.add_child(gs)
	for id in SFIDE:
		var b := _bottone(SFIDE[id], func(): richiesta_sfida.emit(id); chiudi_menu())
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btn_sfide[id] = b
		gs.add_child(b)
	_lbl_record = _label("", 14, null, Color(0.65, 0.7, 0.75))
	v.add_child(_lbl_record)

	var hn := HBoxContainer.new()
	v.add_child(hn)
	hn.add_child(_label("Nome del pilota (per la classifica)  ", 16))
	var nome := LineEdit.new()
	nome.text = Parametri.nome_pilota
	nome.placeholder_text = "scrivi il tuo nome"
	nome.max_length = 20
	nome.custom_minimum_size = Vector2(240, 0)
	nome.text_changed.connect(func(t): Parametri.nome_pilota = t; Parametri.salva())
	hn.add_child(nome)

	v.add_child(_label("Classifica online (piloti di tutti i computer)", 20))
	_lbl_online = _label("", 13, mono, Color(0.85, 0.87, 0.9))
	v.add_child(_lbl_online)
	var hon := HBoxContainer.new()
	v.add_child(hon)
	hon.add_child(_bottone("Aggiorna classifica online", func(): ClassificaOnline.scarica_tutte()))
	ClassificaOnline.aggiornata.connect(func(_s): aggiorna_record())

	v.add_child(_label("Classifica di questo computer", 20))
	_lbl_classifica = _label("", 13, mono, Color(0.85, 0.87, 0.9))
	v.add_child(_lbl_classifica)
	var hcl := HBoxContainer.new()
	v.add_child(hcl)
	hcl.add_child(_bottone("Azzera classifica locale", func(): Classifica.azzera(); aggiorna_record()))

	v.add_child(_label("Postazione del pilota", 20))
	var ga := GridContainer.new()
	ga.columns = 5
	v.add_child(ga)
	for al in ["rossa", "blu"]:
		for pos in ["sinistra", "centro", "destra"]:
			var b := _bottone(("Rossa " if al == "rossa" else "Blu ") + pos,
					func(): richiesta_alleanza.emit(al, pos); chiudi_menu())
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_color_override("font_color", Color("#ff7a7a") if al == "rossa" else Color("#7aa8ff"))
			ga.add_child(b)
		if al == "rossa":
			for _i in 2:
				ga.add_child(Control.new())

	var hm := HBoxContainer.new()
	v.add_child(hm)
	hm.add_child(_label("Musica  ", 18))
	var mus := HSlider.new()
	mus.min_value = 0
	mus.max_value = 1
	mus.step = 0.05
	mus.value = Parametri.volume_musica
	mus.custom_minimum_size = Vector2(220, 30)
	mus.value_changed.connect(func(x):
		Parametri.volume_musica = x
		Parametri.salva()
		if musica:
			musica.aggiorna_volume())
	hm.add_child(mus)
	hm.add_child(_label("   ", 18))
	hm.add_child(_bottone("Apri cartella musica", func(): OS.shell_open(Musica.cartella_utente())))
	hm.add_child(_bottone("Ricarica brani", func():
		if musica:
			musica.ricarica()))

	var hv := HBoxContainer.new()
	v.add_child(hv)
	hv.add_child(_label("Volume  ", 18))
	var vol := HSlider.new()
	vol.min_value = 0
	vol.max_value = 1
	vol.step = 0.05
	vol.value = Parametri.volume
	vol.custom_minimum_size = Vector2(220, 30)
	vol.value_changed.connect(func(x): Parametri.volume = x; Parametri.salva())
	hv.add_child(vol)
	hv.add_child(_label("     Grafica  ", 18))
	var q := OptionButton.new()
	for t in ["Minima (Mac/PC lenti)", "Bassa", "Media", "Alta"]:
		q.add_item(t)
	q.selected = Parametri.qualita
	q.item_selected.connect(func(i): Parametri.qualita = i; Parametri.salva(); qualita_cambiata.emit(i))
	hv.add_child(q)

	v.add_child(_label("Controller", 20))
	_lbl_controller = _label("", 14, null, Color(0.75, 0.8, 0.85))
	v.add_child(_lbl_controller)
	var hc := HBoxContainer.new()
	v.add_child(hc)
	hc.add_child(_bottone("Rimappa i tasti (controller non standard)", func(): avvia_rimappa()))
	hc.add_child(_bottone("Mappa standard", func():
		if input_reader:
			input_reader.ripristina_mappa()
		aggiorna_controller()))

	v.add_child(_label("Pannelli e aiuti (F1-F5 singoli, H o croce su = tutti; trascinali col mouse)", 20))
	var gpn := GridContainer.new()
	gpn.columns = 4
	v.add_child(gpn)
	var nomi_p := {"hud": "HUD sfida", "driver_hub": "Driver Hub", "controller": "Controller", "punteggio": "Punteggio", "urti": "Urti al muro", "barra": "Barra in alto"}
	for k in nomi_p:
		var cb := CheckBox.new()
		cb.text = nomi_p[k]
		cb.button_pressed = Parametri.pannelli.get(k, true)
		cb.toggled.connect(func(x): Parametri.pannelli[k] = x; Parametri.salva(); applica_pannelli())
		gpn.add_child(cb)
		_chk_pannelli[k] = cb
	_chk_schermo = CheckBox.new()
	_chk_schermo.text = "Schermo intero (F11)"
	_chk_schermo.button_pressed = Parametri.schermo_intero
	_chk_schermo.toggled.connect(func(x): schermo_cambiato.emit(x))
	gpn.add_child(_chk_schermo)
	_chk_mirino = CheckBox.new()
	_chk_mirino.text = "Linea di mira del lanciatore"
	_chk_mirino.button_pressed = Parametri.mirino
	_chk_mirino.toggled.connect(func(x): Parametri.mirino = x; Parametri.salva())
	gpn.add_child(_chk_mirino)
	var hpp := HBoxContainer.new()
	v.add_child(hpp)
	hpp.add_child(_bottone("Ripristina posizione dei pannelli", func(): ripristina_posizioni()))

	v.add_child(_label("Parametri (come nel codice Java + taratura)", 20))
	var gp := GridContainer.new()
	gp.columns = 4
	gp.add_theme_constant_override("h_separation", 14)
	v.add_child(gp)
	var def := Parametri.defaults()
	for k in def:
		var l := _label(Parametri.ETICHETTE.get(k, k), 14)
		l.tooltip_text = k
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gp.add_child(l)
		var val = Parametri.get_v(k)
		if typeof(def[k]) == TYPE_BOOL:
			var cb := CheckBox.new()
			cb.button_pressed = val
			cb.toggled.connect(func(x): Parametri.set_v(k, x))
			gp.add_child(cb)
			_param_inputs[k] = cb
		else:
			var s := SpinBox.new()
			s.step = 1 if typeof(def[k]) == TYPE_INT else 0.01
			s.min_value = -10 if k == "PICKUP_POWER" else 0
			s.max_value = 40
			s.value = val
			s.custom_minimum_size = Vector2(96, 0)
			s.value_changed.connect(func(x): Parametri.set_v(k, int(x) if typeof(def[k]) == TYPE_INT else x))
			gp.add_child(s)
			_param_inputs[k] = s

	var hb := HBoxContainer.new()
	v.add_child(hb)
	hb.add_child(_bottone("Valori del codice", func(): Parametri.ripristina_codice(); Parametri.salva(); aggiorna_param()))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)

	v.add_child(_label("Comandi (tra parentesi la tastiera)", 20))
	_lbl_comandi = _label("", 13, null, Color(0.6, 0.64, 0.68))
	v.add_child(_lbl_comandi)


func applica_pannelli() -> void:
	for k in pannelli:
		pannelli[k].visible = Parametri.pannelli.get(k, true)
	for k in _chk_pannelli:
		_chk_pannelli[k].set_pressed_no_signal(Parametri.pannelli.get(k, true))
	if _chk_mirino:
		_chk_mirino.set_pressed_no_signal(Parametri.mirino)
	pannelli_cambiati.emit()


func aggiorna_schermo() -> void:
	if _chk_schermo:
		_chk_schermo.set_pressed_no_signal(Parametri.schermo_intero)


func commuta_pannello(k: String) -> void:
	Parametri.pannelli[k] = not Parametri.pannelli.get(k, true)
	Parametri.salva()
	applica_pannelli()


func commuta_tutti() -> void:
	var qualcuno := false
	for k in Parametri.pannelli:
		if k != "barra" and Parametri.pannelli[k]:
			qualcuno = true
	for k in Parametri.pannelli:
		Parametri.pannelli[k] = not qualcuno
	Parametri.salva()
	applica_pannelli()


func aggiorna_punteggio(p: Dictionary, mia: String, nota: String) -> void:
	if p.is_empty():
		return
	var r: Dictionary = p["rossa"]
	var b: Dictionary = p["blu"]
	punti_grande.text = "ROSSA %3d  ·  %d BLU" % [r["totale"], b["totale"]]
	punti_titolo.text = "Punteggio BIOBUZZ  ·  " + nota
	var d: Dictionary = p[mia]
	var t := PackedStringArray()
	t.append("Alleanza %s" % mia.to_upper())
	t.append("PARK (LOADING ZONE)  %3d" % d["park_teleop"])
	t.append("HIVE TIP x%d        %3d" % [d["tip_n"], d["tip"]])
	t.append("Nella CELL x%d      %3d" % [d["cella_n"], d["cella"]])
	t.append("FLOWER (%d posseduti) %3d" % [d["fiori_n"], d["fiori"]])
	t.append("Bonus NECTAR basso  %3d" % d["bonus_nectar"])
	t.append("GARDEN x%d          %3d" % [d["giardino_n"], d["giardino"]])
	t.append("RP %d  (POLLINATOR 1 %s · 2 %s)" % [d["rp"], "si" if d["rp_poll1"] else "no", "si" if d["rp_poll2"] else "no"])
	punti_dettaglio.text = "\n".join(t)
	punti_grande.add_theme_color_override("font_color", Color("#ff6b6b") if r["totale"] > b["totale"] else (Color("#7aa8ff") if b["totale"] > r["totale"] else Color(0.9, 0.9, 0.9)))


func aggiorna_param() -> void:
	for k in _param_inputs:
		var w = _param_inputs[k]
		if w is CheckBox:
			w.set_pressed_no_signal(Parametri.get_v(k))
		else:
			w.set_value_no_signal(Parametri.get_v(k))


func aggiorna_record() -> void:
	var t := PackedStringArray()
	for id in Classifica.SFIDE:
		t.append(Classifica.SFIDE[id]["nome"] + ":")
		t.append(Classifica.testo(id, 5))
	if _lbl_classifica:
		_lbl_classifica.text = "\n".join(t)
	if _lbl_online:
		var o := PackedStringArray()
		for id in Classifica.SFIDE:
			o.append(Classifica.SFIDE[id]["nome"] + ":")
			o.append(ClassificaOnline.testo(id))
		_lbl_online.text = "\n".join(o)
	var r1 = Classifica.migliore("raccolta")
	var r2 = Classifica.migliore("percorso")
	var r3 = Classifica.migliore("partita")
	_lbl_record.text = "Record:  Raccolta %s · Percorso %s · Partita %s" % [
		Classifica.formatta("raccolta", r1["valore"]) + " (" + r1["nome"] + ")" if r1 else "—",
		Classifica.formatta("percorso", r2["valore"]) + " (" + r2["nome"] + ")" if r2 else "—",
		Classifica.formatta("partita", r3["valore"]) + " (" + r3["nome"] + ")" if r3 else "—"]


func aggiorna_controller() -> void:
	if _lbl_controller == null:
		return
	var nome := input_reader.nome_controller if input_reader else ""
	var tipo := input_reader.tipo_controller() if input_reader else "tastiera"
	var tipi := {"playstation": "PlayStation", "xbox": "Xbox / standard", "nintendo": "Nintendo Switch", "tastiera": "tastiera"}
	_lbl_controller.text = ("Collegato: %s  (etichette %s). Se un tasto non risponde o e' al posto sbagliato, usa \"Rimappa\"." % [nome, tipi[tipo]]) \
			if nome != "" else "Nessun controller: collegane uno (USB o Bluetooth) e premi un tasto. Va bene qualsiasi modello."
	if _lbl_comandi:
		_lbl_comandi.text = testo_comandi()


func testo_comandi() -> String:
	var e := func(a: String) -> String: return input_reader.etichetta(a) if input_reader else a
	return ("GUIDA (uguale in SLOW, NORMALE e FAST): stick SX avanti/indietro e curva, a stick fermo in Y ruota sul posto (W/S, A/D) · stick DX rotazione sul posto (frecce) · %s tenuto SLOW (Shift) · %s tenuto FAST (Spazio)\n" % [e.call("l2"), e.call("r2")]
		+ "RACCOLTA: %s pick up acceso/spento (J) · %s tenuto espelli (K) · %s ruote Gecko laterali accese/spente (Q)\n" % [e.call("pickup"), e.call("espelli"), e.call("gecko")]
		+ "LANCIO: %s volano acceso/spento (F) · %s tenuto tira (E)\n" % [e.call("volano"), e.call("tira")]
		+ "SIMULATORE: %s cambia vista (V) · %s ricomincia (R) · %s menu (Esc) · croce su pannelli (H) · croce giu linea di mira (T)\n" % [e.call("vista"), e.call("start"), e.call("menu")]
		+ "croce sx/dx postazione del pilota (1 2 3) · %s zoom (Z) · %s ricentra (C) · F11 o Alt+Invio (Mac: Ctrl+Cmd+F) schermo intero" % [e.call("zoom"), e.call("ricentra")])


func apri_menu(sfida: String) -> void:
	for id in _btn_sfide:
		_btn_sfide[id].set_pressed_no_signal(id == sfida)
	aggiorna_param()
	aggiorna_record()
	aggiorna_controller()
	menu.visible = true
	menu_aperto = true
	if _btn_sfide.has(sfida):
		_btn_sfide[sfida].grab_focus()


func chiudi_menu() -> void:
	menu.visible = false
	menu_aperto = false
	menu_chiuso.emit()


# ------------------------------------------------------------------ aggiornamento

static func fmt_tempo(t: float) -> String:
	t = maxf(0.0, t)
	var m := int(t / 60.0)
	var s := t - m * 60
	return "%d:%04.1f" % [m, s]


func aggiorna(logica: DriveLogic, robot: Robot, hud: PackedStringArray, inp: Dictionary, nome_pad: String, tempo_hub: String) -> void:
	var c := logica.mode_color()
	dh_banner.text = logica.mode_banner()
	dh_banner.add_theme_color_override("font_color", c)
	hud_modo.text = logica.mode_banner()
	hud_modo.add_theme_color_override("font_color", c)
	var righe := logica.telemetry_lines()
	if input_reader:
		var ep := input_reader.etichetta("pickup")
		righe[5] = righe[5].replace("(B per fermare)", "(%s per fermare)" % ep).replace("(A per avviare)", "(%s per avviare)" % ep)
		_dh_aiuto.text = "%s = slow   %s = fast" % [input_reader.etichetta("l2"), input_reader.etichetta("r2")]
	dh_corpo.text = "\n".join(righe)
	dh_tempo.text = tempo_hub
	hud_righe.text = "\n".join(hud)
	hud_urti.text = "Urti al muro: %d" % robot.bumps
	barra_nome.text = ("Controller: " + nome_pad) if nome_pad != "" else "Nessun controller: usa la tastiera (WASD, frecce, Shift, Spazio)"
	pad.inp = inp
	pad.queue_redraw()


func mostra_messaggio(titolo: String, testo: String, sotto: String) -> void:
	msg_titolo.text = titolo
	msg_testo.text = testo
	msg_sotto.text = sotto
	messaggio.visible = true


func nascondi_messaggio() -> void:
	messaggio.visible = false


func mostra_avviso(t: String, durata := 3.0) -> void:
	avviso.text = t
	_avviso_t = durata


func testo_flottante(pos_schermo: Vector2, t: String, cattivo := false) -> void:
	var l := _label(t, 20, null, Color("#ff6b6b") if cattivo else Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.position = pos_schermo - Vector2(30, 12)
	floats_layer.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y - 60, 1.1)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1)
	tw.tween_callback(l.queue_free)


func _process(dt: float) -> void:
	if _remap_attesa > 0.0:
		_remap_attesa -= dt
	if _avviso_t > 0.0:
		_avviso_t -= dt
		avviso.modulate.a = clampf(_avviso_t, 0.0, 1.0)


# ------------------------------------------------------------------ pannelli trascinabili

func _imposta_trascinamento() -> void:
	# aspetta che i pannelli siano visibili (all'avvio c'e' il menu di apertura) e abbiano
	# il testo e la loro altezza definitiva
	while not visible:
		await get_tree().process_frame
	for _k in 3:
		await get_tree().process_frame
	# posizioni di partenza: Driver Hub e controller in colonna a destra
	var vs := get_viewport().get_visible_rect().size
	var dh: Control = pannelli["driver_hub"]
	var pc: Control = pannelli["controller"]
	_pos_default = {
		"hud": Vector2(14, 58),
		"urti": Vector2(vs.x - 380 - 14 - 190, 58),
		"driver_hub": Vector2(vs.x - 380, 58),
		"controller": Vector2(vs.x - 380, 58 + dh.size.y + 12),
		"punteggio": Vector2(14, vs.y - 14 - pannelli["punteggio"].size.y),
	}
	for k in _pos_default:
		var c: Control = pannelli[k]
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.position = Parametri.posizioni_pannelli.get(k, _pos_default[k])
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.mouse_default_cursor_shape = Control.CURSOR_MOVE
		c.tooltip_text = "Trascina per spostare"
		c.gui_input.connect(_drag_input.bind(c, k))
		_tieni_dentro(c)


func _drag_input(ev: InputEvent, c: Control, k: String) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_drag = c
			_drag_off = ev.global_position - c.position
		elif _drag == c:
			_drag = null
			Parametri.posizioni_pannelli[k] = c.position
			Parametri.salva()
	elif ev is InputEventMouseMotion and _drag == c:
		c.position = ev.global_position - _drag_off
		_tieni_dentro(c)


func _tieni_dentro(c: Control) -> void:
	var vs := get_viewport().get_visible_rect().size
	c.position = c.position.clamp(Vector2.ZERO, (vs - c.size).max(Vector2.ZERO))


func ripristina_posizioni() -> void:
	Parametri.posizioni_pannelli = {}
	Parametri.salva()
	for k in _pos_default:
		pannelli[k].position = _pos_default[k]


# ------------------------------------------------------------------ rimappatura controller

func _costruisci_rimappa(root: Control) -> void:
	_remap_pannello = _pannello(Color(0.06, 0.07, 0.09, 0.98), 14)
	_remap_pannello.set_anchors_preset(Control.PRESET_CENTER)
	_remap_pannello.custom_minimum_size = Vector2(620, 220)
	_remap_pannello.position = Vector2(-310, -110)
	_remap_pannello.visible = false
	root.add_child(_remap_pannello)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_remap_pannello.add_child(v)
	v.add_child(_label("Rimappa il controller", 26, null, ARANCIO))
	_remap_testo = _label("", 20, null, Color.WHITE)
	_remap_testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_remap_testo)
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(_bottone("Salta questo comando", func(): _remap_avanti()))
	h.add_child(_bottone("Annulla", func(): _remap_pannello.visible = false; _remap_coda = []))


func rimappa_attiva() -> bool:
	return _remap_pannello != null and _remap_pannello.visible


func avvia_rimappa() -> void:
	if input_reader == null or input_reader.device < 0:
		mostra_avviso("Collega un controller e premi un suo tasto, poi riprova", 3.0)
		return
	_remap_coda = InputReader.AZIONI.keys()
	_remap_nuova = {}
	# posizione di riposo degli assi (alcuni grilletti stanno a -1 da fermi)
	_remap_riposo = {}
	for a in 10:
		_remap_riposo[a] = Input.get_joy_axis(input_reader.device, a)
	_remap_pannello.visible = true
	_remap_attesa = 0.4
	_remap_mostra()


func _remap_mostra() -> void:
	if _remap_coda.is_empty():
		input_reader.salva_mappa(_remap_nuova)
		_remap_pannello.visible = false
		aggiorna_controller()
		mostra_avviso("Mappa salvata per " + input_reader.nome_controller, 3.0)
		return
	var a: String = _remap_coda[0]
	_remap_testo.text = "Premi il tasto (o muovi la levetta) per:\n\n   %s\n\n(%d comandi rimasti)" % [InputReader.AZIONI[a], _remap_coda.size()]


func _remap_avanti() -> void:
	if not _remap_coda.is_empty():
		_remap_coda.pop_front()
	_remap_attesa = 0.35
	_remap_mostra()


## Riceve gli eventi mentre l'assistente e' aperto. true = evento usato.
func cattura_rimappa(ev: InputEvent) -> bool:
	if _remap_coda.is_empty() or _remap_attesa > 0.0:
		return false
	if input_reader and ev.device != input_reader.device and (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
		return false
	var a: String = _remap_coda[0]
	if ev is InputEventJoypadButton and ev.pressed:
		_remap_nuova[a] = {"t": "b", "i": ev.button_index}
		_remap_avanti()
		return true
	if ev is InputEventJoypadMotion:
		var riposo: float = _remap_riposo.get(ev.axis, 0.0)
		var delta: float = ev.axis_value - riposo
		if absf(delta) > 0.6:
			var m := {"t": "a", "i": ev.axis, "s": signf(delta)}
			if a == "sx_y":
				m["s"] = -signf(delta)       # spinto in alto = negativo, come l'SDK FTC
			if a in ["l2", "r2"] and riposo < -0.5:
				m["bipolare"] = true          # grilletto che a riposo vale -1
				m["s"] = 1.0
			_remap_nuova[a] = m
			_remap_avanti()
			return true
	return false
