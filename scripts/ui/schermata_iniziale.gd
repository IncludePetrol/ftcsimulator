class_name SchermataIniziale
extends CanvasLayer
## Menu di apertura: titolo, nome del pilota, Gioca / Tutorial / Classifica / Opzioni /
## Crediti / Esci. Dietro, il campo ripreso da una telecamera che gira piano.
## Si usa col mouse o col controller (croce/stick per spostarsi, tasto in basso per scegliere).

signal gioca(sfida: String)
signal tutorial
signal opzioni
signal esci

const VERSIONE := "1.2.1"
const AUTORE := "Andrea Parolini"
const ARANCIO := Color("#ffb020")
const SFIDE := [
	["libera", "Guida libera", "Gira per il campo senza tempo e senza punteggio: il posto giusto per prendere la mano."],
	["raccolta", "Raccolta 2:00", "Raccogli piu' POLLEN che puoi in due minuti."],
	["percorso", "Percorso", "Passa le 4 porte di coni in ordine e parcheggia nel riquadro giallo. Ogni cono toccato: +2 s."],
	["partita", "Partita", "Come in gara, solo TeleOp: 2:00 con il punteggio BIOBUZZ ufficiale. Ribalta la HIVE!"],
]

var ui: Interfaccia
var aperta := false
var _radice: Control
var _destra: PanelContainer
var _contenuto: VBoxContainer
var _primo: Button
var _bottoni: Array[Button] = []
var _lbl_online: Label


func _ready() -> void:
	layer = 20
	_costruisci()


func _costruisci() -> void:
	_radice = Control.new()
	_radice.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radice.theme = Stile.tema()
	add_child(_radice)
	# sfumatura scura a sinistra per leggere bene sopra il campo
	var sf := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.035, 0.045, 0.94))
	g.set_color(1, Color(0.03, 0.035, 0.045, 0.0))
	g.set_offset(0, 0.35)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	sf.texture = gt
	sf.stretch_mode = TextureRect.STRETCH_SCALE
	sf.set_anchors_preset(Control.PRESET_FULL_RECT)
	sf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radice.add_child(sf)

	var sx := VBoxContainer.new()
	sx.anchor_top = 0.0
	sx.anchor_bottom = 1.0
	sx.offset_left = 70
	sx.offset_top = 60
	sx.offset_bottom = -40
	sx.offset_right = 70 + 460
	sx.add_theme_constant_override("separation", 10)
	_radice.add_child(sx)

	var logo := TextureRect.new()
	logo.texture = load("res://icon.png")
	logo.custom_minimum_size = Vector2(96, 96)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logo.visible = false   # nel menu basta la scritta: il logo e' l'icona dell'app
	sx.add_child(logo)
	sx.add_child(ui._label("FTC SIMULATOR", 58, Stile.titolo, Color.WHITE))
	sx.add_child(ui._label("BIOBUZZ  ·  2026-2027", 24, Stile.titolo, ARANCIO))
	var sotto := ui._label("Allenati a guidare lo StarterBot goBILDA sul campo ufficiale,\ncon la stessa logica di guida del robot vero.", 16, null, Color(0.75, 0.78, 0.82))
	sx.add_child(sotto)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 14)
	sx.add_child(sp)

	var hn := HBoxContainer.new()
	sx.add_child(hn)
	hn.add_child(ui._label("Pilota  ", 18))
	var nome := LineEdit.new()
	nome.text = Parametri.nome_pilota
	nome.placeholder_text = "il tuo nickname"
	nome.max_length = 20
	nome.custom_minimum_size = Vector2(260, 40)
	nome.add_theme_font_size_override("font_size", 18)
	nome.text_changed.connect(func(t): Parametri.nome_pilota = t; Parametri.salva())
	hn.add_child(nome)

	var voci := [
		["▶  Gioca", _mostra_sfide],
		["Tutorial", func(): tutorial.emit()],
		["Classifica", _mostra_classifica],
		["Opzioni e controller", func(): opzioni.emit()],
		["Crediti", _mostra_crediti],
		["Esci", func(): esci.emit()],
	]
	for v in voci:
		var b := _bottone_grande(v[0], v[1])
		sx.add_child(b)
		_bottoni.append(b)
	_primo = _bottoni[0]
	nome.focus_neighbor_bottom = nome.get_path_to(_primo)
	_primo.focus_neighbor_top = _primo.get_path_to(nome)

	var spf := Control.new()
	spf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sx.add_child(spf)
	sx.add_child(ui._label("Creato da %s   ·   versione %s" % [AUTORE, VERSIONE], 15, null, Color(0.6, 0.64, 0.7)))
	sx.add_child(ui._label("Croce / stick per scegliere, %s per confermare" % _tasto_conferma(), 13, null, Color(0.5, 0.54, 0.6)))

	_destra = ui._pannello(Color(0.05, 0.055, 0.065, 0.9), 14)
	_destra.anchor_left = 0.0
	_destra.anchor_top = 0.0
	_destra.anchor_bottom = 1.0
	_destra.anchor_right = 1.0
	_destra.offset_left = 600
	_destra.offset_right = -60
	_destra.offset_top = 90
	_destra.offset_bottom = -90
	_destra.visible = false
	_radice.add_child(_destra)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_destra.add_child(sc)
	_contenuto = VBoxContainer.new()
	_contenuto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contenuto.add_theme_constant_override("separation", 12)
	sc.add_child(_contenuto)


func _tasto_conferma() -> String:
	if ui and ui.input_reader and ui.input_reader.device >= 0:
		return ui.input_reader.etichetta("pickup")
	return "Invio"


func _bottone_grande(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", Stile.testo)
	b.add_theme_font_size_override("font_size", 22)
	var n := Stile.box(Color(1, 1, 1, 0.07), 4, Color(ARANCIO, 0.8), 18)
	var h := Stile.box(ARANCIO, 4, ARANCIO, 18)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_color_override("font_hover_color", Color.BLACK)
	b.add_theme_color_override("font_focus_color", Color.BLACK)
	b.add_theme_color_override("font_pressed_color", Color.BLACK)
	b.pressed.connect(cb)
	return b


func apri() -> void:
	aperta = true
	visible = true
	_destra.visible = false
	_primo.grab_focus.call_deferred()


func chiudi() -> void:
	aperta = false
	visible = false


func _svuota() -> void:
	for c in _contenuto.get_children():
		c.queue_free()
	_destra.visible = true


func _mostra_sfide() -> void:
	_svuota()
	_contenuto.add_child(ui._label("SCEGLI LA SFIDA", 30, Stile.titolo, ARANCIO))
	var al := HBoxContainer.new()
	_contenuto.add_child(al)
	al.add_child(ui._label("Alleanza:  ", 18))
	for a in ["rossa", "blu"]:
		var b := ui._bottone("  " + a.to_upper() + "  ", func(): Parametri.alleanza = a; Parametri.salva(); _mostra_sfide())
		b.toggle_mode = true
		b.button_pressed = Parametri.alleanza == a
		b.add_theme_color_override("font_color", Color("#ff7a7a") if a == "rossa" else Color("#7aa8ff"))
		al.add_child(b)
	var primo: Button = null
	for s in SFIDE:
		var b := _bottone_grande(s[1], func(): gioca.emit(s[0]))
		b.custom_minimum_size = Vector2(320, 46)
		_contenuto.add_child(b)
		var d := ui._label(s[2], 15, null, Color(0.72, 0.75, 0.8))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_contenuto.add_child(d)
		if primo == null or s[0] == Parametri.sfida:
			primo = b
	primo.grab_focus.call_deferred()


func _mostra_classifica() -> void:
	_svuota()
	_contenuto.add_child(ui._label("CLASSIFICA ONLINE", 30, Stile.titolo, ARANCIO))
	_contenuto.add_child(ui._label("I migliori piloti di tutti i computer (serve internet).", 15, null, Color(0.7, 0.74, 0.8)))
	_lbl_online = ui._label("", 15, ui.mono)
	_contenuto.add_child(_lbl_online)
	_su_aggiornata("")
	if not ClassificaOnline.aggiornata.is_connected(_su_aggiornata):
		ClassificaOnline.aggiornata.connect(_su_aggiornata)
	var b := ui._bottone("Aggiorna", func(): ClassificaOnline.scarica_tutte())
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_contenuto.add_child(b)
	_contenuto.add_child(ui._label("SU QUESTO COMPUTER", 22, Stile.titolo, ARANCIO))
	var loc := PackedStringArray()
	for id in Classifica.SFIDE:
		loc.append(Classifica.SFIDE[id]["nome"] + ":")
		loc.append(Classifica.testo(id, 5))
	_contenuto.add_child(ui._label("\n".join(loc), 15, ui.mono))
	b.grab_focus.call_deferred()
	ClassificaOnline.scarica_tutte()


func _su_aggiornata(_s: String) -> void:
	if not is_instance_valid(_lbl_online):
		return
	var righe := PackedStringArray()
	for id in Classifica.SFIDE:
		righe.append(Classifica.SFIDE[id]["nome"] + ":")
		righe.append(ClassificaOnline.testo(id))
		righe.append("")
	_lbl_online.text = "\n".join(righe)


func _mostra_crediti() -> void:
	_svuota()
	_contenuto.add_child(ui._label("CREDITI", 30, Stile.titolo, ARANCIO))
	var testo := """Ideato, progettato e programmato da
%s

Campo BIOBUZZ: modello CAD ufficiale AndyMark (am-5850) / FIRST Tech Challenge.
Robot: goBILDA FTC StarterBot 2026-2027 (CAD 3200-2627-0003).
Regole e punteggio: BIOBUZZ Competition Manual e Event Field Setup Guide di FIRST.
Motore di gioco: Godot Engine 4.6 con fisica Jolt.
Font: Chakra Petch (SIL Open Font License 1.1).
Musica di gioco: "Retroracing Nightlife / Into the night", mix di glitchart da
"Into the Night" di cosmac e "Retroracing Nightlife" di Bogart VGM (CC-BY 4.0, OpenGameArt).

FIRST, FIRST Tech Challenge e BIOBUZZ sono marchi di FIRST.
goBILDA e AndyMark sono marchi dei rispettivi proprietari.
Progetto non ufficiale, gratuito, fatto per allenarsi.

Codice: github.com/IncludePetrol/ftcsimulator""" % AUTORE
	var l := ui._label(testo, 17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_contenuto.add_child(l)
	var b := ui._bottone("Indietro", func(): _destra.visible = false; _bottoni[4].grab_focus())
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_contenuto.add_child(b)
	b.grab_focus.call_deferred()


func _unhandled_input(ev: InputEvent) -> void:
	if not aperta:
		return
	# "indietro" (Esc / tasto destro del rombo) chiude il pannello di destra
	if _destra.visible and (ev.is_action_pressed("ui_cancel")):
		_destra.visible = false
		_primo.grab_focus()
		get_viewport().set_input_as_handled()
