class_name Interfaccia
extends CanvasLayer
## Tutta l'interfaccia (in italiano): barra in alto, HUD, pannello Driver Hub,
## controller, messaggi, menu di pausa a tutto schermo diviso in sezioni
## (sfida, classifica, audio, grafica, comandi, robot).

signal richiesta_sfida(id: String)
signal richiesta_reset
signal richiesta_vista
signal richiesta_alleanza(alleanza: String, posizione: String)
signal menu_chiuso
signal qualita_cambiata(q: int)
signal esci
signal menu_principale

const ARANCIO := Color("#f57e25")
const GRIGIO := Color(0.6, 0.64, 0.7)
## Voci del menu di pausa (a sinistra). Quelle con una funzione _sez_<id> hanno un pannello a destra.
const VOCI_MENU := [
	["riprendi", "Riprendi"],
	["ricomincia", "Ricomincia la sfida"],
	["sfida", "Sfida e postazione"],
	["classifica", "Classifica"],
	["audio", "Audio"],
	["grafica", "Grafica e pannelli"],
	["comandi", "Comandi"],
	["robot", "Robot e taratura"],
	["aggiornamenti", "Aggiornamenti"],
	["principale", "Menu principale"],
	["esci", "Esci dal gioco"],
]
## Tabella dei comandi: [nome, azioni della tastiera, azione del controller]
const RIGHE_COMANDI := [
	["Avanti / indietro", ["avanti", "indietro"], "sx_y"],
	["Curva a sinistra / destra", ["sinistra", "destra"], "sx_x"],
	["Rotazione sul posto", ["ruota_sx", "ruota_dx"], "dx_x"],
	["SLOW (tenuto)", ["l2"], "l2"],
	["FAST (tenuto)", ["r2"], "r2"],
	["Pick up acceso / spento", ["pickup"], "pickup"],
	["Espelli (tenuto)", ["espelli"], "espelli"],
	["Ruote Gecko accese / spente", ["gecko"], "gecko"],
	["Lanciatore acceso / spento", ["volano"], "volano"],
	["Tira (tenuto)", ["tira"], "tira"],
	["Cambia vista", ["vista"], "vista"],
	["Zoom della vista", ["zoom"], "zoom"],
	["Ricentra la vista", ["ricentra"], "ricentra"],
	["Ricomincia (avanti nel tutorial)", ["start"], "start"],
	["Menu", [], "menu"],
	["Mostra / nascondi i pannelli", ["pannelli"], "pannelli"],
	["Linea di mira", ["mirino"], "mirino"],
	["Postazione a sinistra", ["post_sx"], "post_sx"],
	["Postazione a destra", ["post_dx"], "post_dx"],
]
const NOMI_TASTIERA := {"avanti": "Avanti", "indietro": "Indietro", "sinistra": "Curva a sinistra",
	"destra": "Curva a destra", "ruota_sx": "Ruota a sinistra", "ruota_dx": "Ruota a destra"}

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
var _avviso_nel_menu := false
var menu: Control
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
var input_reader: InputReader
var _dh_aiuto: Label
var _lbl_controller: Label
var _tabella: TabellaClassifica
var musica: Node
var _voci_menu := {}          # id -> pulsante a sinistra
var _sezioni := {}            # id -> contenuto a destra
var _sezione := ""
var _destra: PanelContainer
var _scorri: ScrollContainer
var _menu_titolo: Label
var _menu_sotto: Label
var _menu_aiuto: Label
var _da_titolo := false
var _btn_postazioni := {}
var _slider_audio := {}       # nome variabile -> [HSlider, Label]
var _nome_pilota: LineEdit
var _qualita: OptionButton
var _cmd_btn := {}            # "t:azione" (tastiera) / "c:azione" (controller) -> Button
var _remap_fondo: ColorRect
var _remap_pannello: PanelContainer
var _remap_titolo: Label
var _remap_testo: Label
var _remap_salta: Button
var _remap_modo := ""         # "assistente" | "tastiera" | "controller"
var _remap_tasto := ""        # pulsante della tabella da cui e' partito il cambio
var _remap_coda: Array = []
var _remap_nuova := {}
var _remap_riposo := {}
var _remap_attesa := 0.0
var _remap_dopo := 0.0
var _drag: Control
var _drag_off := Vector2.ZERO
var _pos_default := {}
var _lbl_aggiornamento: Label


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
	barra_nome = _label("", 15, null, Color(0.7, 0.74, 0.78))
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
	root.move_child(avviso, -1)   # gli avvisi sopra il menu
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
	# a tutto schermo come il menu principale: le voci a sinistra, il contenuto della voce a destra
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	root.add_child(menu)
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.025, 0.03, 0.84)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(fondo)     # copre il campo e blocca i clic verso i pannelli sotto
	menu.add_child(Stile.sfumatura(0.96))

	var sx := VBoxContainer.new()
	sx.anchor_bottom = 1.0
	sx.offset_left = 70
	sx.offset_top = 50
	sx.offset_bottom = -30
	sx.offset_right = 70 + 420
	sx.add_theme_constant_override("separation", 8)
	menu.add_child(sx)
	_menu_titolo = _label("PAUSA", 52, Stile.titolo, Color.WHITE)
	sx.add_child(_menu_titolo)
	_menu_sotto = _label("", 20, Stile.titolo, Stile.ARANCIO)
	sx.add_child(_menu_sotto)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	sx.add_child(sp)
	for voce in VOCI_MENU:
		var id: String = voce[0]
		var b := Stile.bottone_grande(voce[1], func(): _scegli(id), 380, 44, 20)
		b.focus_entered.connect(func(): _anteprima(id))
		sx.add_child(b)
		_voci_menu[id] = b
	var spf := Control.new()
	spf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sx.add_child(spf)
	_menu_aiuto = _label("", 13, null, Color(0.5, 0.54, 0.6))
	_menu_aiuto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sx.add_child(_menu_aiuto)

	_destra = _pannello(Color(0.05, 0.055, 0.065, 0.92))
	_destra.anchor_right = 1.0
	_destra.anchor_bottom = 1.0
	_destra.offset_left = 540
	_destra.offset_right = -50
	_destra.offset_top = 50
	_destra.offset_bottom = -50
	_destra.visible = false
	menu.add_child(_destra)
	_scorri = ScrollContainer.new()
	_scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scorri.follow_focus = true
	_destra.add_child(_scorri)
	var pila := VBoxContainer.new()
	pila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scorri.add_child(pila)
	for voce in VOCI_MENU:
		var id: String = voce[0]
		if not has_method("_sez_" + id):
			continue
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 12)
		v.visible = false
		pila.add_child(v)
		_sezioni[id] = v
		v.add_child(_label(voce[1].to_upper(), 30, Stile.titolo, Stile.ARANCIO))
		call("_sez_" + id, v)


func _sottotitolo(v: Control, t: String, nota := "") -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, 6)
	v.add_child(s)
	v.add_child(_label(t.to_upper(), 19, Stile.titolo))
	if nota != "":
		var l := _label(nota, 14, null, GRIGIO)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)


func _sez_sfida(v: VBoxContainer) -> void:
	for s in SchermataIniziale.SFIDE:
		var id: String = s[0]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		v.add_child(h)
		var b := _bottone(s[1], func(): richiesta_sfida.emit(id); chiudi_menu())
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(230, 44)
		_btn_sfide[id] = b
		h.add_child(b)
		var d := _label(s[2], 15, null, Color(0.72, 0.75, 0.8))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(d)
	_lbl_record = _label("", 14, null, Color(0.65, 0.7, 0.75))
	_lbl_record.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_lbl_record)
	_sottotitolo(v, "Alleanza e postazione del pilota", "Cambiarle fa ricominciare la sfida.")
	var ga := GridContainer.new()
	ga.columns = 3
	v.add_child(ga)
	for al in ["rossa", "blu"]:
		for pos in ["sinistra", "centro", "destra"]:
			var b := _bottone(("Rossa " if al == "rossa" else "Blu ") + pos,
					func(): richiesta_alleanza.emit(al, pos); chiudi_menu())
			b.toggle_mode = true
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_color_override("font_color", Color("#ff7a7a") if al == "rossa" else Color("#7aa8ff"))
			_btn_postazioni[al + pos] = b
			ga.add_child(b)


func _sez_classifica(v: VBoxContainer) -> void:
	var hn := HBoxContainer.new()
	v.add_child(hn)
	hn.add_child(_label("Nome del pilota  ", 17))
	_nome_pilota = LineEdit.new()
	_nome_pilota.text = Parametri.nome_pilota
	_nome_pilota.placeholder_text = "il tuo nickname"
	_nome_pilota.max_length = 20
	_nome_pilota.custom_minimum_size = Vector2(260, 40)
	_nome_pilota.text_changed.connect(func(t): Parametri.nome_pilota = t; Parametri.salva())
	hn.add_child(_nome_pilota)
	_tabella = TabellaClassifica.new()
	_tabella.sfida = Parametri.sfida
	v.add_child(_tabella)
	var b := _bottone("Azzera la classifica di questo computer", func(): Classifica.azzera(); aggiorna_record())
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)


func _sez_audio(v: VBoxContainer) -> void:
	var nota := _label("Le modifiche si sentono subito. Il volume Generale regola tutto il resto.", 14, null, GRIGIO)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nota)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 16)
	v.add_child(g)
	for r in [["volume", "Generale", "tutto il gioco"],
			["volume_musica", "Musica", "menu e partite"],
			["volume_effetti", "Suoni del campo", "urti, palline, sirene della partita"],
			["volume_motori", "Robot", "motori di guida, pick up, lanciatore"]]:
		var k: String = r[0]
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 0)
		nv.custom_minimum_size = Vector2(230, 0)
		nv.add_child(_label(r[1], 18))
		nv.add_child(_label(r[2], 12, null, GRIGIO))
		g.add_child(nv)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 1
		s.step = 0.05
		s.value = float(Parametri.get(k))
		s.custom_minimum_size = Vector2(300, 30)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(s)
		var pct := _label("%d%%" % roundi(s.value * 100), 18)
		pct.custom_minimum_size = Vector2(64, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(pct)
		s.value_changed.connect(_su_volume.bind(k, pct))
		_slider_audio[k] = [s, pct]
	_sottotitolo(v, "Musica personale", "Metti file .ogg o .mp3 nella cartella della musica: suonano nel menu e in partita, insieme ai brani del gioco.")
	var hm := HBoxContainer.new()
	v.add_child(hm)
	hm.add_child(_bottone("Apri cartella musica", func(): OS.shell_open(Musica.cartella_utente())))
	hm.add_child(_bottone("Ricarica brani", func():
		if musica:
			musica.ricarica()))


func _su_volume(x: float, k: String, pct: Label) -> void:
	Parametri.set(k, x)
	Parametri.applica_audio()
	Parametri.salva()
	pct.text = "%d%%" % roundi(x * 100)
	if k == "volume_musica" and musica:
		musica.aggiorna_volume()


func _sez_grafica(v: VBoxContainer) -> void:
	var hq := HBoxContainer.new()
	v.add_child(hq)
	hq.add_child(_label("Qualita' della grafica  ", 17))
	_qualita = OptionButton.new()
	for t in ["Minima (Mac/PC lenti)", "Bassa", "Media", "Alta"]:
		_qualita.add_item(t)
	_qualita.selected = Parametri.qualita
	_qualita.custom_minimum_size = Vector2(240, 40)
	_qualita.item_selected.connect(func(i): Parametri.qualita = i; Parametri.salva(); qualita_cambiata.emit(i))
	hq.add_child(_qualita)
	_chk_schermo = CheckBox.new()
	_chk_schermo.text = "Schermo intero (F11)"
	_chk_schermo.button_pressed = Parametri.schermo_intero
	_chk_schermo.toggled.connect(func(x): schermo_cambiato.emit(x))
	v.add_child(_chk_schermo)
	_chk_mirino = CheckBox.new()
	_chk_mirino.text = "Linea di mira del lanciatore"
	_chk_mirino.button_pressed = Parametri.mirino
	_chk_mirino.toggled.connect(func(x): Parametri.mirino = x; Parametri.salva())
	v.add_child(_chk_mirino)
	_sottotitolo(v, "Pannelli in partita", "F1-F5 uno alla volta, H o croce ↑ tutti insieme. In partita si spostano trascinandoli col mouse.")
	var gpn := GridContainer.new()
	gpn.columns = 3
	gpn.add_theme_constant_override("h_separation", 24)
	v.add_child(gpn)
	var nomi_p := {"hud": "HUD sfida", "driver_hub": "Driver Hub", "controller": "Controller", "punteggio": "Punteggio", "urti": "Urti al muro", "barra": "Barra in alto"}
	for k in nomi_p:
		var cb := CheckBox.new()
		cb.text = nomi_p[k]
		cb.button_pressed = Parametri.pannelli.get(k, true)
		cb.toggled.connect(func(x): Parametri.pannelli[k] = x; Parametri.salva(); applica_pannelli())
		gpn.add_child(cb)
		_chk_pannelli[k] = cb
	var b := _bottone("Ripristina la posizione dei pannelli", func(): ripristina_posizioni())
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)


func _sez_comandi(v: VBoxContainer) -> void:
	_lbl_controller = _label("", 15, null, Color(0.75, 0.8, 0.85))
	_lbl_controller.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_lbl_controller)
	var nota := _label("Clicca su un tasto e premi quello nuovo. Se era gia' usato da un altro comando, i due si scambiano.", 14, null, GRIGIO)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nota)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for t in ["COMANDO", "TASTIERA", "CONTROLLER"]:
		g.add_child(_label(t, 14, Stile.titolo, Stile.ARANCIO))
	for r in RIGHE_COMANDI:
		var nome := _label(r[0], 16)
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(nome)
		var ht := HBoxContainer.new()
		g.add_child(ht)
		if r[1].is_empty():
			var fisso := _bottone_tasto("Esc", Callable())
			fisso.disabled = true
			fisso.tooltip_text = "Esc apre sempre il menu"
			ht.add_child(fisso)
		for a in r[1]:
			var b := _bottone_tasto("", func(): _cattura("tastiera", a))
			_cmd_btn["t:" + a] = b
			ht.add_child(b)
		var c: String = r[2]
		var bc := _bottone_tasto("", func(): _cattura("controller", c))
		_cmd_btn["c:" + c] = bc
		g.add_child(bc)
	var fissi := _label("Sempre attivi: Esc menu · F1-F5 un pannello · F11 o Alt+Invio schermo intero (Mac: Ctrl+Cmd+F) · 1 2 3 postazione del pilota.", 13, null, GRIGIO)
	fissi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(fissi)
	var hb := HBoxContainer.new()
	v.add_child(hb)
	hb.add_child(_bottone("Tastiera predefinita", func():
		if input_reader:
			input_reader.ripristina_tasti()
		aggiorna_controller()))
	hb.add_child(_bottone("Controller predefinito", func():
		if input_reader:
			input_reader.ripristina_mappa()
		aggiorna_controller()))
	hb.add_child(_bottone("Assistente controller", func(): avvia_rimappa()))
	var na := _label("L'assistente chiede tutti i comandi del controller uno dopo l'altro: utile con i controller non standard.", 13, null, GRIGIO)
	na.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(na)


func _bottone_tasto(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(118, 36)
	b.add_theme_font_override("font", sans)
	b.add_theme_font_size_override("font_size", 15)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _sez_robot(v: VBoxContainer) -> void:
	var nota := _label("Le costanti del codice Java del robot e i parametri di taratura del simulatore. Si salvano da soli.", 14, null, GRIGIO)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nota)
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
			s.max_value = 90 if k == "LANCIO_ANGOLO" else 40
			s.value = val
			s.custom_minimum_size = Vector2(96, 0)
			s.value_changed.connect(func(x): Parametri.set_v(k, int(x) if typeof(def[k]) == TYPE_INT else x))
			gp.add_child(s)
			_param_inputs[k] = s
	var b := _bottone("Rimetti i valori del codice", func(): Parametri.ripristina_codice(); Parametri.salva(); aggiorna_param())
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)


func _sez_aggiornamenti(v: VBoxContainer) -> void:
	_lbl_aggiornamento = _label("", 17)
	_lbl_aggiornamento.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_lbl_aggiornamento)
	var cb := CheckBox.new()
	cb.text = "Controlla gli aggiornamenti all'avvio"
	cb.button_pressed = Aggiornamento.controllo_automatico
	cb.toggled.connect(Aggiornamento.imposta_controllo_automatico)
	v.add_child(cb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	h.add_child(_bottone("Controlla ora", func(): Aggiornamento.controlla(true)))
	h.add_child(_bottone("Tutte le versioni (GitHub)", func(): OS.shell_open(Aggiornamento.PAGINA_VERSIONI)))
	var nota := _label("Le versioni nuove arrivano dalle release su GitHub. Su Windows il gioco si aggiorna da solo, "
			+ "dopo averti chiesto il permesso; su Mac si apre la pagina da cui scaricarla. Impostazioni, comandi e classifica restano.", 14, null, GRIGIO)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nota)
	Aggiornamento.stato_cambiato.connect(_aggiorna_testo_aggiornamento)
	_aggiorna_testo_aggiornamento()


func _aggiorna_testo_aggiornamento() -> void:
	var A := Aggiornamento
	var t := "Versione installata: %s\n" % A.versione_locale()
	if A.stato == FinestraAggiornamento.S.CONTROLLO:
		t += "Controllo su GitHub…"
	elif not A.release.is_empty():
		t += "E' disponibile la versione %s." % A.release["versione"]
	elif A.esito == "ultima":
		t += "Hai gia' l'ultima versione."
	elif A.esito == "errore":
		t += A.errore
	_lbl_aggiornamento.text = t


# ------------------------------------------------------------------ navigazione del menu

func _anteprima(id: String) -> void:
	# col controller basta spostarsi su una voce per vederne il contenuto
	if _sezioni.has(id):
		_mostra_sezione(id)
	else:
		_destra.visible = false


func _scegli(id: String) -> void:
	match id:
		"riprendi":
			chiudi_menu()
		"ricomincia":
			richiesta_sfida.emit(Parametri.sfida)
			chiudi_menu()
		"principale":
			menu_principale.emit()
		"esci":
			esci.emit()
		_:
			_mostra_sezione(id)
			var f := _primo_focus(_sezioni[id])
			if f:
				f.grab_focus()


func _mostra_sezione(id: String) -> void:
	if _sezione != id:
		_scorri.scroll_vertical = 0
	_sezione = id
	for k in _sezioni:
		_sezioni[k].visible = k == id
	_destra.visible = true
	match id:
		"sfida", "classifica":
			aggiorna_record()
		"comandi":
			aggiorna_controller()
		"robot":
			aggiorna_param()


func _primo_focus(n: Node) -> Control:
	for c in n.get_children():
		if c is Control and c.visible:
			if c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and c.disabled):
				return c
			var r := _primo_focus(c)
			if r:
				return r
	return null


func _unhandled_input(ev: InputEvent) -> void:
	# tasto "indietro" del controller (◯ / B / A Nintendo): dal contenuto torna alle voci,
	# dalle voci chiude il menu. Esc della tastiera chiude sempre (lo gestisce main).
	if not menu_aperto or rimappa_attiva() or not (ev is InputEventJoypadButton) or not ev.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	var f := get_viewport().gui_get_focus_owner()
	if f and _destra.visible and _destra.is_ancestor_of(f) and _voci_menu.has(_sezione):
		_voci_menu[_sezione].grab_focus()
	else:
		chiudi_menu()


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
	if _tabella:
		if Classifica.SFIDE.has(Parametri.sfida):
			_tabella.mostra(Parametri.sfida)
		else:
			_tabella.aggiorna()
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
	_lbl_controller.text = ("Controller collegato: %s  (tasti %s)." % [nome, tipi[tipo]]) \
			if nome != "" else "Nessun controller: collegane uno (USB o Bluetooth) e premi un suo tasto per cambiarne i comandi. Va bene qualsiasi modello."
	aggiorna_comandi()


func aggiorna_comandi() -> void:
	if input_reader == null:
		return
	var c_ok := input_reader.device >= 0
	for k in _cmd_btn:
		var b: Button = _cmd_btn[k]
		var a: String = k.substr(2)
		if k.begins_with("t:"):
			b.text = input_reader.etichetta_tasto(a)
		else:
			b.text = input_reader.etichetta_controller(a) if c_ok else "—"
			b.disabled = not c_ok
			b.tooltip_text = "" if c_ok else "Collega un controller"


## Nome leggibile di un comando (per i messaggi della rimappatura).
func _nome_comando(azione: String) -> String:
	if NOMI_TASTIERA.has(azione):
		return NOMI_TASTIERA[azione]
	for r in RIGHE_COMANDI:
		if r[2] == azione or azione in r[1]:
			return r[0]
	return azione


func _testo_tastiera() -> String:
	if input_reader == null:
		return "Nessun controller: usa la tastiera"
	return "Nessun controller: tastiera  ·  %s avanti/indietro  ·  %s curva  ·  %s ruota" % [
		input_reader.etichetta_tasto("sx_y"), input_reader.etichetta_tasto("sx_x"), input_reader.etichetta_tasto("dx_x")]


func apri_menu(sfida: String, da_titolo := false) -> void:
	_da_titolo = da_titolo
	_menu_titolo.text = "OPZIONI" if da_titolo else "PAUSA"
	var nome_sfida := "Tutorial"
	for s in SchermataIniziale.SFIDE:
		if s[0] == sfida:
			nome_sfida = s[1]
	_menu_sotto.text = "" if da_titolo else "%s  ·  ALLEANZA %s" % [nome_sfida.to_upper(), Parametri.alleanza.to_upper()]
	_menu_sotto.visible = not da_titolo
	_voci_menu["riprendi"].text = "INDIETRO" if da_titolo else "RIPRENDI"
	for id in ["ricomincia", "sfida", "principale"]:
		_voci_menu[id].visible = not da_titolo
	for id in _btn_sfide:
		_btn_sfide[id].set_pressed_no_signal(id == sfida)
	for k in _btn_postazioni:
		_btn_postazioni[k].set_pressed_no_signal(k == Parametri.alleanza + Parametri.posizione)
	for k in _slider_audio:
		_slider_audio[k][0].set_value_no_signal(float(Parametri.get(k)))
		_slider_audio[k][1].text = "%d%%" % roundi(float(Parametri.get(k)) * 100)
	if _nome_pilota:
		_nome_pilota.text = Parametri.nome_pilota
	if _qualita:
		_qualita.selected = Parametri.qualita
	aggiorna_schermo()
	applica_pannelli()
	aggiorna_param()
	aggiorna_record()
	aggiorna_controller()
	if input_reader and input_reader.device >= 0:
		var t := input_reader.tipo_controller()
		_menu_aiuto.text = "Croce / stick per scegliere  ·  %s conferma  ·  %s indietro" % [
			InputReader.nome_pulsante(t, JOY_BUTTON_A), InputReader.nome_pulsante(t, JOY_BUTTON_B)]
	else:
		_menu_aiuto.text = "Mouse, oppure frecce e Invio  ·  Esc = %s" % ("indietro" if da_titolo else "riprendi")
	_sezione = ""
	_destra.visible = false
	menu.visible = true
	menu_aperto = true
	_voci_menu["riprendi"].grab_focus()


func chiudi_menu() -> void:
	if rimappa_attiva():
		_chiudi_rimappa()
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
	barra_nome.text = ("Controller: " + nome_pad) if nome_pad != "" else _testo_tastiera()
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
	_avviso_nel_menu = menu_aperto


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
	if _remap_dopo > 0.0:
		_remap_dopo -= dt
	if _avviso_t > 0.0:
		_avviso_t -= dt
		avviso.modulate.a = clampf(_avviso_t, 0.0, 1.0)
	# nel menu si vedono solo gli avvisi nati nel menu (es. tasti scambiati), non quelli della partita
	avviso.visible = not menu_aperto or _avviso_nel_menu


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


# ------------------------------------------------------------------ cambio dei comandi

func _costruisci_rimappa(root: Control) -> void:
	# fondo scuro a tutto schermo: mentre si aspetta il tasto, il resto del menu non si tocca
	_remap_fondo = ColorRect.new()
	_remap_fondo.color = Color(0, 0, 0, 0.6)
	_remap_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_remap_fondo.visible = false
	root.add_child(_remap_fondo)
	_remap_pannello = _pannello(Color(0.06, 0.07, 0.09, 0.98), 14)
	_remap_pannello.anchor_left = 0.5
	_remap_pannello.anchor_right = 0.5
	_remap_pannello.anchor_top = 0.5
	_remap_pannello.anchor_bottom = 0.5
	_remap_pannello.offset_left = -330
	_remap_pannello.offset_right = 330
	_remap_pannello.offset_top = -140
	_remap_pannello.offset_bottom = 140
	_remap_fondo.add_child(_remap_pannello)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_remap_pannello.add_child(v)
	_remap_titolo = _label("", 26, Stile.titolo, Stile.ARANCIO)
	v.add_child(_remap_titolo)
	_remap_testo = _label("", 20, null, Color.WHITE)
	_remap_testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_remap_testo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_remap_testo)
	var h := HBoxContainer.new()
	v.add_child(h)
	_remap_salta = _bottone("Salta questo comando", func(): _remap_avanti())
	h.add_child(_remap_salta)
	h.add_child(_bottone("Annulla", func(): _chiudi_rimappa()))


## true mentre si aspetta un tasto da assegnare (e per un attimo dopo, cosi' il tasto premuto
## non vale anche come comando, per esempio Esc che chiuderebbe il menu).
func rimappa_attiva() -> bool:
	return (_remap_fondo != null and _remap_fondo.visible) or _remap_dopo > 0.0


## Assistente: tutti i comandi del controller uno dopo l'altro.
func avvia_rimappa() -> void:
	if input_reader == null or input_reader.device < 0:
		mostra_avviso("Collega un controller e premi un suo tasto, poi riprova", 3.0)
		return
	_remap_modo = "assistente"
	_remap_coda = InputReader.AZIONI.keys()
	_remap_nuova = {}
	_remap_tasto = ""
	_apri_rimappa("Assistente controller")


## Un comando solo: modo "tastiera" o "controller".
func _cattura(modo: String, azione: String) -> void:
	if input_reader == null:
		return
	if modo == "controller" and input_reader.device < 0:
		mostra_avviso("Collega un controller e premi un suo tasto, poi riprova", 3.0)
		return
	_remap_modo = modo
	_remap_coda = [azione]
	_remap_tasto = ("t:" if modo == "tastiera" else "c:") + azione
	_apri_rimappa("Cambia comando")


func _apri_rimappa(titolo: String) -> void:
	# posizione di riposo degli assi (alcuni grilletti stanno a -1 da fermi)
	_remap_riposo = {}
	if input_reader.device >= 0:
		for a in 10:
			_remap_riposo[a] = Input.get_joy_axis(input_reader.device, a)
	_remap_titolo.text = titolo
	_remap_salta.visible = _remap_modo == "assistente"
	_remap_fondo.visible = true
	_remap_attesa = 0.3
	_remap_mostra()


func _chiudi_rimappa() -> void:
	_remap_fondo.visible = false
	_remap_coda = []
	_remap_dopo = 0.3
	aggiorna_controller()
	if _cmd_btn.has(_remap_tasto) and menu_aperto:
		_cmd_btn[_remap_tasto].grab_focus()


func _remap_mostra() -> void:
	if _remap_coda.is_empty():
		if _remap_modo == "assistente":
			input_reader.salva_mappa(_remap_nuova)
			mostra_avviso("Mappa salvata per " + input_reader.nome_controller, 3.0)
		_chiudi_rimappa()
		return
	var a: String = _remap_coda[0]
	match _remap_modo:
		"tastiera":
			_remap_testo.text = "Premi il nuovo tasto per:\n\n   %s\n\n(adesso: %s  ·  Esc = annulla)" % [
				_nome_comando(a), input_reader.etichetta_tasto(a)]
		"controller":
			_remap_testo.text = "Premi il tasto del controller (o muovi la levetta / il grilletto) per:\n\n   %s\n\n(adesso: %s  ·  Esc o Annulla per lasciarlo com'e')" % [
				InputReader.AZIONI.get(a, _nome_comando(a)), input_reader.etichetta_controller(a)]
		_:
			_remap_testo.text = "Premi il tasto (o muovi la levetta) per:\n\n   %s\n\n(%d comandi rimasti)" % [InputReader.AZIONI[a], _remap_coda.size()]


func _remap_avanti() -> void:
	if not _remap_coda.is_empty():
		_remap_coda.pop_front()
	_remap_attesa = 0.35
	_remap_mostra()


func _assegnato(altra: String, etichetta: String) -> void:
	if altra != "":
		mostra_avviso("Scambiato con \"%s\", che ora usa %s" % [_nome_comando(altra), etichetta], 4.0)
	_remap_coda = []
	_remap_mostra()


## Riceve gli eventi mentre si aspetta un tasto (main li chiama prima di tutto il resto).
func cattura_rimappa(ev: InputEvent) -> bool:
	if _remap_coda.is_empty():
		return false
	if ev is InputEventKey:
		if not ev.pressed or ev.echo:
			return true
		var k: int = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
		if k == KEY_ESCAPE:
			_chiudi_rimappa()
			return true
		if _remap_modo != "tastiera" or _remap_attesa > 0.0:
			return true
		var a: String = _remap_coda[0]
		if k in InputReader.TASTI_FISSI:
			_remap_testo.text = "%s e' un tasto fisso del simulatore: scegline un altro per\n\n   %s\n\n(Esc = annulla)" % [
				InputReader.nome_tasto(k), _nome_comando(a)]
			return true
		var altra := input_reader.imposta_tasto(a, k)
		_assegnato(altra, input_reader.etichetta_tasto(altra) if altra != "" else "")
		return true
	if _remap_modo == "tastiera" or _remap_attesa > 0.0:
		return ev is InputEventJoypadButton or ev is InputEventJoypadMotion
	if input_reader and ev.device != input_reader.device and (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
		return false
	var m := {}
	var a2: String = _remap_coda[0]
	if ev is InputEventJoypadButton and ev.pressed:
		m = {"t": "b", "i": ev.button_index}
	elif ev is InputEventJoypadMotion:
		var riposo: float = _remap_riposo.get(ev.axis, 0.0)
		var delta: float = ev.axis_value - riposo
		if absf(delta) > 0.6:
			m = {"t": "a", "i": ev.axis, "s": signf(delta)}
			if a2 == "sx_y":
				m["s"] = -signf(delta)       # spinto in alto = negativo, come l'SDK FTC
			if a2 in ["l2", "r2"] and riposo < -0.5:
				m["bipolare"] = true          # grilletto che a riposo vale -1
				m["s"] = 1.0
	if m.is_empty():
		return false
	if _remap_modo == "assistente":
		_remap_nuova[a2] = m
		_remap_avanti()
	else:
		var altra2 := input_reader.imposta_controller(a2, m)
		_assegnato(altra2, input_reader.etichetta_controller(altra2) if altra2 != "" else "")
	return true
