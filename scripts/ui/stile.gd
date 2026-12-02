class_name Stile
extends RefCounted
## Stile grafico dell'interfaccia: squadrato (niente angoli arrotondati), font Chakra Petch
## (Google Fonts, licenza SIL OFL 1.1: assets/font/OFL.txt), accento arancio.

const ARANCIO := Color("#ffb020")
const FONDO := Color(0.055, 0.063, 0.078, 0.94)
const TESTO := Color(0.9, 0.92, 0.94)
const TESTO_SPENTO := Color(0.6, 0.64, 0.7)

static var testo: Font = load("res://assets/font/ChakraPetch-SemiBold.ttf")
static var titolo: Font = load("res://assets/font/ChakraPetch-Bold.ttf")
static var _tema: Theme


static func box(col: Color, bordo_sx := 0, col_bordo := ARANCIO, margine := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(0)
	s.border_width_left = bordo_sx
	s.border_color = col_bordo
	s.content_margin_left = margine
	s.content_margin_right = margine
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


## Pulsante grande dei menu (menu principale e menu di pausa): filo arancio a sinistra,
## arancio pieno quando e' selezionato.
static func bottone_grande(txt: String, cb: Callable, larghezza := 380.0, altezza := 48.0, font := 22) -> Button:
	var b := Button.new()
	b.text = txt.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(larghezza, altezza)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", testo)
	b.add_theme_font_size_override("font_size", font)
	var n := box(Color(1, 1, 1, 0.07), 4, Color(ARANCIO, 0.8), 18)
	var h := box(ARANCIO, 4, ARANCIO, 18)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("hover_pressed", h)
	b.add_theme_color_override("font_hover_color", Color.BLACK)
	b.add_theme_color_override("font_focus_color", Color.BLACK)
	b.add_theme_color_override("font_pressed_color", Color.BLACK)
	b.add_theme_color_override("font_hover_pressed_color", Color.BLACK)
	b.pressed.connect(cb)
	return b


## Sfumatura scura da sinistra, per leggere i menu sopra il campo.
static func sfumatura(opacita := 0.94) -> TextureRect:
	var sf := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.035, 0.045, opacita))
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
	return sf


## Tema comune a tutti i menu (pulsanti, caselle, campi di testo, barre).
static func tema() -> Theme:
	if _tema:
		return _tema
	var t := Theme.new()
	t.default_font = testo
	t.default_font_size = 16
	# pulsanti: grigio scuro con filo arancio a sinistra; selezionato/sotto il mouse = arancio pieno
	var n := box(Color(1, 1, 1, 0.07), 3, Color(ARANCIO, 0.55))
	var h := box(ARANCIO, 3, ARANCIO)
	var p := box(ARANCIO.darkened(0.15), 3, ARANCIO)
	var d := box(Color(1, 1, 1, 0.03), 3, Color(1, 1, 1, 0.1))
	for cls in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_stylebox("normal", cls, n if cls in ["Button", "OptionButton"] else box(Color(0, 0, 0, 0)))
		t.set_stylebox("hover", cls, h)
		t.set_stylebox("focus", cls, h)
		t.set_stylebox("pressed", cls, p if cls in ["Button", "OptionButton"] else box(Color(0, 0, 0, 0)))
		t.set_stylebox("hover_pressed", cls, h)
		t.set_stylebox("disabled", cls, d)
		t.set_color("font_color", cls, TESTO)
		t.set_color("font_hover_color", cls, Color.BLACK)
		t.set_color("font_focus_color", cls, Color.BLACK)
		t.set_color("font_pressed_color", cls, Color.BLACK)
		t.set_color("font_hover_pressed_color", cls, Color.BLACK)
	# caselle: spuntate restano col testo chiaro (il fondo e' trasparente); selezionate col
	# controller hanno un fondo arancio leggero, non pieno, cosi' il testo si legge sempre
	for cls in ["CheckBox", "CheckButton"]:
		t.set_color("font_pressed_color", cls, TESTO)
		t.set_color("font_focus_color", cls, TESTO)
		t.set_stylebox("focus", cls, box(Color(ARANCIO, 0.22), 3, ARANCIO))
	# un pulsante "acceso" (es. la sfida scelta) resta arancio scuro anche senza il mouse
	t.set_stylebox("pressed", "Button", box(Color(ARANCIO, 0.35), 3, ARANCIO))
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	var le := box(Color(0, 0, 0, 0.35), 0)
	le.border_width_bottom = 2
	le.border_color = Color(ARANCIO, 0.6)
	t.set_stylebox("normal", "LineEdit", le)
	var lef := le.duplicate() as StyleBoxFlat
	lef.border_color = ARANCIO
	lef.bg_color = Color(0, 0, 0, 0.5)
	t.set_stylebox("focus", "LineEdit", lef)
	t.set_stylebox("panel", "PopupMenu", box(Color("#15181d"), 0, ARANCIO, 8))
	t.set_stylebox("hover", "PopupMenu", box(ARANCIO))
	t.set_color("font_hover_color", "PopupMenu", Color.BLACK)
	t.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.1), 0))
	t.set_stylebox("fill", "ProgressBar", box(ARANCIO, 0))
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.15), 0, ARANCIO, 0))
	t.set_stylebox("grabber_area", "HSlider", box(ARANCIO, 0, ARANCIO, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ARANCIO, 0, ARANCIO, 0))
	for sb in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb, box(Color(1, 1, 1, 0.05), 0, ARANCIO, 0))
		t.set_stylebox("grabber", sb, box(Color(1, 1, 1, 0.25), 0, ARANCIO, 0))
		t.set_stylebox("grabber_highlight", sb, box(ARANCIO, 0, ARANCIO, 0))
		t.set_stylebox("grabber_pressed", sb, box(ARANCIO, 0, ARANCIO, 0))
	t.set_stylebox("panel", "TooltipPanel", box(Color("#15181d"), 0))
	_tema = t
	return t
