class_name FinestraAggiornamento
extends CanvasLayer
## Finestra "Aggiornamento disponibile": novita', pulsanti Aggiorna ora / Piu' tardi / Salta
## questa versione, poi barra del download. Sta sopra a tutto (menu principale e menu di pausa).
## Si apre dal menu principale quando l'autoload Aggiornamento trova una release nuova, o da
## "Controlla ora" nel menu. Col controller: croce per spostarsi, tasto in basso per scegliere,
## tasto a destra = Piu' tardi / Annulla.

const S = preload("res://scripts/aggiornamento.gd").Stato

var aperta := false
var _pannello: PanelContainer
var _titolo: Label
var _versioni: Label
var _note: Label
var _scorri: ScrollContainer
var _stato: Label
var _barra: ProgressBar
var _pulsanti: HBoxContainer
var _focus_prima: Control


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_costruisci()
	Aggiornamento.stato_cambiato.connect(_aggiorna)
	Aggiornamento.avanzamento.connect(_su_avanzamento)
	Aggiornamento.disponibile.connect(func(manuale): if manuale: apri())


func _costruisci() -> void:
	var radice := Control.new()
	radice.set_anchors_preset(Control.PRESET_FULL_RECT)
	radice.theme = Stile.tema()
	add_child(radice)
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.6)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	radice.add_child(fondo)   # blocca i clic verso i menu sotto
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	radice.add_child(centro)
	_pannello = PanelContainer.new()
	var sb := Stile.box(Stile.FONDO, 5, Stile.ARANCIO, 28)
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	_pannello.add_theme_stylebox_override("panel", sb)
	_pannello.custom_minimum_size = Vector2(760, 0)
	centro.add_child(_pannello)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_pannello.add_child(v)
	_titolo = _label("AGGIORNAMENTO DISPONIBILE", 30, Stile.titolo, Stile.ARANCIO)
	v.add_child(_titolo)
	_versioni = _label("", 18, null, Color.WHITE)
	v.add_child(_versioni)
	_scorri = ScrollContainer.new()
	_scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scorri.custom_minimum_size = Vector2(0, 260)
	v.add_child(_scorri)
	_note = _label("", 15, null, Color(0.78, 0.81, 0.85))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scorri.add_child(_note)
	_stato = _label("", 15, null, Stile.TESTO_SPENTO)
	_stato.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_stato)
	_barra = ProgressBar.new()
	_barra.custom_minimum_size = Vector2(0, 22)
	_barra.show_percentage = false
	v.add_child(_barra)
	_pulsanti = HBoxContainer.new()
	_pulsanti.add_theme_constant_override("separation", 12)
	v.add_child(_pulsanti)


func _label(txt: String, size: int, font: Font = null, col := Stile.TESTO) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", col)
	return l


func apri() -> void:
	if Aggiornamento.release.is_empty():
		return
	if not aperta:
		_focus_prima = get_viewport().gui_get_focus_owner()
	aperta = true
	visible = true
	_scorri.scroll_vertical = 0
	_aggiorna()


func chiudi() -> void:
	aperta = false
	visible = false
	if is_instance_valid(_focus_prima) and _focus_prima.is_visible_in_tree():
		_focus_prima.grab_focus()
	_focus_prima = null


func _aggiorna() -> void:
	if not aperta:
		return
	var A := Aggiornamento
	var r: Dictionary = A.release
	if r.is_empty():
		chiudi()
		return
	_versioni.text = "Versione %s   ·   tu hai la %s" % [r.get("versione", "?"), A.versione_locale()]
	var note: String = r.get("note", "")
	_note.text = note if note != "" else "Nessuna nota per questa versione."
	_barra.visible = A.stato in [S.SCARICAMENTO, S.VERIFICA]
	var tasti := []   # [testo, funzione]
	match A.stato:
		S.SCARICAMENTO:
			_stato.text = "Scarico la nuova versione…"
			_su_avanzamento(A.fatti, A.totale)
			tasti = [["Annulla", A.annulla]]
		S.VERIFICA:
			_stato.text = "Controllo che il file sia integro…"
			tasti = [["Annulla", A.annulla]]
		S.INSTALLAZIONE:
			_stato.text = "Installo e riavvio con la nuova versione…"
		S.ERRORE:
			_stato.text = A.errore
			_stato.add_theme_color_override("font_color", Color("#ff8a7a"))
			tasti = [["Riprova", A.aggiorna], ["Apri la pagina di download", A.apri_pagina],
					["Chiudi", func(): A.chiudi_errore(); chiudi()]]
		_:
			var motivo: String = A.motivo_manuale()
			if motivo == "":
				_stato.text = "Il gioco si chiude e si riapre da solo. Impostazioni, comandi e classifica restano."
				tasti = [["Aggiorna ora", A.aggiorna]]
			else:
				_stato.text = motivo
				tasti = [["Apri la pagina di download", func(): A.apri_pagina(); chiudi()]]
			tasti.append(["Piu' tardi", chiudi])
			tasti.append(["Salta questa versione", func(): A.salta(); chiudi()])
	if A.stato != S.ERRORE:
		_stato.add_theme_color_override("font_color", Stile.TESTO_SPENTO)
	_metti_pulsanti(tasti)


func _metti_pulsanti(tasti: Array) -> void:
	var testi := tasti.map(func(t): return t[0])
	var attuali := _pulsanti.get_children().map(func(b): return b.text)
	if testi == attuali:
		return
	var aveva_focus := false
	for b in _pulsanti.get_children():
		aveva_focus = aveva_focus or b.has_focus()
		_pulsanti.remove_child(b)
		b.queue_free()
	var nuovi: Array[Button] = []
	for t in tasti:
		var b := Button.new()
		b.text = t[0]
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(t[1])
		_pulsanti.add_child(b)
		nuovi.append(b)
	# il focus resta nella finestra: frecce e croce girano solo fra questi pulsanti
	for i in nuovi.size():
		var b := nuovi[i]
		var sx := nuovi[(i - 1 + nuovi.size()) % nuovi.size()]
		var dx := nuovi[(i + 1) % nuovi.size()]
		b.focus_neighbor_left = b.get_path_to(sx)
		b.focus_neighbor_right = b.get_path_to(dx)
		b.focus_neighbor_top = b.get_path_to(b)
		b.focus_neighbor_bottom = b.get_path_to(b)
		b.focus_previous = b.get_path_to(sx)
		b.focus_next = b.get_path_to(dx)
	if not nuovi.is_empty():
		nuovi[0].grab_focus.call_deferred()
	elif aveva_focus:
		get_viewport().gui_release_focus()


func _su_avanzamento(fatti: int, totale: int) -> void:
	if not aperta:
		return
	_barra.max_value = maxi(totale, 1)
	_barra.value = fatti
	if Aggiornamento.stato == S.SCARICAMENTO:
		_stato.text = "Scarico la nuova versione…   %.0f / %.0f MB" % [fatti / 1048576.0, totale / 1048576.0] if totale > 0 \
				else "Scarico la nuova versione…   %.0f MB" % (fatti / 1048576.0)


func _input(ev: InputEvent) -> void:
	if not aperta:
		return
	if ev.is_action_pressed("ui_cancel"):
		var A := Aggiornamento
		match A.stato:
			S.SCARICAMENTO, S.VERIFICA:
				A.annulla()
			S.INSTALLAZIONE:
				pass
			S.ERRORE:
				A.chiudi_errore()
				chiudi()
			_:
				chiudi()
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey or ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		# niente tasti verso il gioco o i menu sotto, tranne quelli che servono ai pulsanti
		if not (ev.is_action("ui_accept") or ev.is_action("ui_left") or ev.is_action("ui_right")
				or ev.is_action("ui_focus_next") or ev.is_action("ui_focus_prev")):
			get_viewport().set_input_as_handled()
