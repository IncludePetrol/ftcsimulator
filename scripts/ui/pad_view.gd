class_name PadView
extends Control
## Visualizzazione del controller: due stick col pallino, barre dei grilletti e pulsanti accesi.
## Le etichette seguono il controller collegato (PlayStation ✕◯□△, Xbox A B X Y, Nintendo B A Y X).

var inp: Dictionary = {}
var font: Font
var etichette: InputReader
const ARANCIO := Color("#f57e25")
const BLU := Color("#2f7bf6")
const GRIGIO := Color(0.6, 0.64, 0.68)


func _e(azione: String, fallback: String) -> String:
	return etichette.etichetta(azione) if etichette else fallback


func _draw() -> void:
	var r := 42.0
	_stick(Vector2(70, 54), r, inp.get("left_x", 0.0), inp.get("left_y", 0.0), ARANCIO, "Stick SX: guida")
	_stick(Vector2(260, 54), r, inp.get("right_x", 0.0), 0.0, BLU, "Stick DX: ruota")
	var y := 122.0
	_barra(Vector2(0, y), _e("l2", "L2") + " slow", inp.get("lt", 0.0))
	_barra(Vector2(170, y), _e("r2", "R2") + " fast", inp.get("rt", 0.0))
	_tasto(Vector2(0, y + 26), _e("pickup", "✕") + "  pick up " + ("ON" if inp.get("pickup_on", false) else "off"),
			inp.get("pickup_on", false), 104)
	_tasto(Vector2(110, y + 26), _e("espelli", "◯") + "  espelli", inp.get("espelli", false), 104)
	_tasto(Vector2(220, y + 26), _e("volano", "□") + "  volano", inp.get("volano_on", false), 110)
	_tasto(Vector2(0, y + 54), _e("gecko", "L1") + "  Gecko", inp.get("gecko", false), 104)
	_tasto(Vector2(110, y + 54), _e("tira", "R1") + "  tira", inp.get("lancia", false), 104)
	_tasto(Vector2(220, y + 54), _e("vista", "△") + "  vista", false, 110)


func _stick(c: Vector2, r: float, x: float, y: float, col: Color, nome: String) -> void:
	draw_arc(c, r, 0, TAU, 48, Color(GRIGIO, 0.5), 2.0, true)
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(GRIGIO, 0.15))
	draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(GRIGIO, 0.15))
	draw_circle(c + Vector2(x, y) * (r - 8), 9.0, col)
	if font:
		draw_string(font, c + Vector2(-r, r + 16), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GRIGIO)


func _barra(p: Vector2, nome: String, v: float) -> void:
	if font:
		draw_string(font, p + Vector2(0, 11), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GRIGIO)
	var b := Rect2(p + Vector2(64, 1), Vector2(92, 10))
	draw_rect(b, Color(0.17, 0.19, 0.22))
	draw_rect(Rect2(b.position, Vector2(b.size.x * clampf(v, 0, 1), b.size.y)), ARANCIO if v > 0.5 else Color(ARANCIO, 0.55))


func _tasto(p: Vector2, nome: String, on: bool, w := 160.0) -> void:
	var rect := Rect2(p, Vector2(w, 24))
	draw_rect(rect, Color(0.9, 0.92, 0.94) if on else Color(0.17, 0.19, 0.22))
	if font:
		draw_string(font, p + Vector2(8, 17), nome, HORIZONTAL_ALIGNMENT_LEFT, w - 10, 12, Color(0.08, 0.09, 0.1) if on else GRIGIO)
