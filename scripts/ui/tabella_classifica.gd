class_name TabellaClassifica
extends VBoxContainer
## Classifiche di una sfida alla volta: prime 10 online e prime 10 di questo computer, affiancate.
## Una riga per pilota, con il suo risultato migliore; le proprie righe sono in arancione.
## Usata nel menu principale e nel menu di pausa.

const ARANCIO := Color("#ffb020")
const CHIARO := Color(0.93, 0.94, 0.96)
const GRIGIO := Color(0.66, 0.7, 0.76)
const N := 10

var sfida := "raccolta"
var _schede := {}
var _online: GridContainer
var _locale: GridContainer
var _stato: Label


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	if not Classifica.SFIDE.has(sfida):
		sfida = "raccolta"
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 6)
	add_child(barra)
	var gruppo := ButtonGroup.new()
	for id in Classifica.SFIDE:
		var b := _bottone(Classifica.SFIDE[id]["nome"].to_upper(), func(): mostra(id))
		b.toggle_mode = true
		b.button_group = gruppo
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_entered.connect(func(): mostra(id))   # col controller basta spostarsi sulla scheda
		barra.add_child(b)
		_schede[id] = b
	barra.add_child(_bottone("AGGIORNA", func(): _stato.text = "Scarico la classifica online..."; ClassificaOnline.scarica_tutte()))

	_stato = _testo("", 14, GRIGIO)
	add_child(_stato)
	var colonne := HBoxContainer.new()
	colonne.add_theme_constant_override("separation", 36)
	add_child(colonne)
	_online = _colonna(colonne, "ONLINE")
	_locale = _colonna(colonne, "QUESTO COMPUTER")
	add_child(_testo("Per ogni pilota conta solo il risultato migliore.", 13, GRIGIO))
	ClassificaOnline.aggiornata.connect(_su_aggiornata)
	mostra(sfida)


## Scheda della sfida mostrata (per dare il focus col controller).
var primo: Button:
	get:
		return _schede.get(sfida, null)


func mostra(id: String) -> void:
	sfida = id
	if _schede.has(id):
		_schede[id].set_pressed_no_signal(true)
	aggiorna()


func aggiorna() -> void:
	if _online == null:
		return
	var uid: String = ClassificaOnline.uid
	_riempi(_online, ClassificaOnline.voci.get(sfida, []),
			func(v): return uid != "" and v.get("uid", "") == uid)
	var io := Classifica.chiave(Parametri.nome_pilota)
	_riempi(_locale, Classifica.voci(sfida),
			func(v): return io != "" and Classifica.chiave(str(v["nome"])) == io)
	match ClassificaOnline.stato:
		"ok":
			_stato.text = "Classifica online aggiornata."
		"offline":
			_stato.text = "Classifica online non raggiungibile (niente internet?): sotto l'ultima scaricata."
		_:
			_stato.text = "Scarico la classifica online..."


func _su_aggiornata(s: String) -> void:
	if s == "" or s == sfida:
		aggiorna()


func _riempi(g: GridContainer, voci: Array, mia: Callable) -> void:
	for c in g.get_children():
		g.remove_child(c)
		c.queue_free()
	if voci.is_empty():
		g.add_child(_testo("", 16))
		g.add_child(_testo("nessun risultato", 16, GRIGIO))
		g.add_child(_testo("", 16))
		return
	for i in mini(N, voci.size()):
		var v: Dictionary = voci[i]
		var col := ARANCIO if mia.call(v) else (CHIARO if i < 3 else GRIGIO)
		var pos := _testo("%d." % (i + 1), 17, col)
		pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pos.custom_minimum_size = Vector2(34, 0)
		g.add_child(pos)
		var nome := _testo(str(v["nome"]), 17, col)
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nome.clip_text = true
		nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		g.add_child(nome)
		var val := _testo(Classifica.formatta(sfida, float(v["valore"])), 17, col)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.custom_minimum_size = Vector2(110, 0)
		g.add_child(val)


func _colonna(padre: Control, titolo: String) -> GridContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	padre.add_child(v)
	var t := _testo(titolo + "  ·  PRIME %d" % N, 18, ARANCIO, Stile.titolo)
	v.add_child(t)
	var linea := ColorRect.new()
	linea.color = Color(ARANCIO, 0.5)
	linea.custom_minimum_size = Vector2(0, 2)
	v.add_child(linea)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 4)
	v.add_child(g)
	return g


func _testo(t: String, size: int, col := CHIARO, font: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font if font else Stile.testo)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _bottone(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_override("font", Stile.testo)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	return b
