class_name Loghi
extends RefCounted
## Disegno dei loghi (proposte). disegna(ci, n, rect) su un CanvasItem.
const ARANCIO := Color("#ffb020")
const ARANCIO2 := Color("#f29100")
const SCURO := Color("#14171c")
const GIALLO := Color("#ffe15a")


static func _smusso(r: Rect2, c: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([a + Vector2(c, 0), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])


static func _esa(c: Vector2, r: float, rot := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in 6:
		var a := deg_to_rad(60.0 * k + 30.0) + rot
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p


static func _robot(ci: CanvasItem, c: Vector2, s: float, col: Color, fondo: Color, rot := 0.0) -> void:
	var xf := Transform2D(rot, c)
	ci.draw_set_transform_matrix(xf)
	for y in [-0.55, 0.0, 0.55]:
		for x in [-0.62, 0.62]:
			ci.draw_rect(Rect2(Vector2(x - 0.17, y - 0.22) * s, Vector2(0.34, 0.44) * s), col)
	ci.draw_rect(Rect2(Vector2(-0.4, -0.85) * s, Vector2(0.8, 1.7) * s), col)
	ci.draw_rect(Rect2(Vector2(-0.28, -0.7) * s, Vector2(0.56, 0.42) * s), fondo)
	ci.draw_circle(Vector2(0, 0.3) * s, 0.2 * s, fondo)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -1.12) * s, Vector2(0.18, -0.92) * s, Vector2(-0.18, -0.92) * s]), col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func disegna(ci: CanvasItem, n: int, r: Rect2, f_bold: Font) -> void:
	var c := r.get_center()
	var L := r.size.x
	match n:
		1:   # esagono del nido d'ape + robot, fondo squadrato
			ci.draw_rect(r, SCURO)
			ci.draw_colored_polygon(_esa(c, L * 0.42), ARANCIO)
			ci.draw_polyline(_esa(c, L * 0.36) + PackedVector2Array([_esa(c, L * 0.36)[0]]), Color(SCURO, 0.25), L * 0.015)
			_robot(ci, c, L * 0.2, SCURO, ARANCIO)
		2:   # monogramma FTC / SIM con angolo tagliato
			ci.draw_colored_polygon(_smusso(r, L * 0.16), SCURO)
			ci.draw_rect(Rect2(r.position + Vector2(L * 0.14, L * 0.72), Vector2(L * 0.72, L * 0.035)), ARANCIO)
			var s1 := int(L * 0.36)
			var w1 := f_bold.get_string_size("FTC", HORIZONTAL_ALIGNMENT_LEFT, -1, s1).x
			ci.draw_string(f_bold, Vector2(c.x - w1 / 2.0, r.position.y + L * 0.5), "FTC", HORIZONTAL_ALIGNMENT_LEFT, -1, s1, Color.WHITE)
			var s2 := int(L * 0.15)
			var w2 := f_bold.get_string_size("SIMULATOR", HORIZONTAL_ALIGNMENT_LEFT, -1, s2).x
			ci.draw_string(f_bold, Vector2(c.x - w2 / 2.0, r.position.y + L * 0.67), "SIMULATOR", HORIZONTAL_ALIGNMENT_LEFT, -1, s2, ARANCIO)
			ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(L - L * 0.16, 0), r.position + Vector2(L, 0), r.position + Vector2(L, L * 0.16)]), ARANCIO)
		3:   # POLLEN: pallina forata su quadrato arancio smussato
			ci.draw_colored_polygon(_smusso(r, L * 0.12), ARANCIO)
			ci.draw_circle(c, L * 0.33, SCURO)
			ci.draw_circle(c, L * 0.27, GIALLO)
			for k in 6:
				var a := deg_to_rad(60.0 * k)
				ci.draw_colored_polygon(_esa(c + Vector2(cos(a), sin(a)) * L * 0.15, L * 0.045), Color(SCURO, 0.85))
			ci.draw_colored_polygon(_esa(c, L * 0.045), Color(SCURO, 0.85))
		4:   # robot in diagonale con scie di velocita' in un telaio squadrato
			ci.draw_rect(r, SCURO)
			ci.draw_rect(r.grow(-L * 0.06), ARANCIO, false, L * 0.035)
			var avanti := Vector2(1, -1).normalized()
			var lat := Vector2(1, 1).normalized()
			var cr := c + avanti * L * 0.08
			for k in 3:
				var o := lat * L * 0.11 * (k - 1)
				var lun: float = [0.22, 0.32, 0.22][k] * L
				ci.draw_line(cr - avanti * L * 0.3 + o, cr - avanti * (L * 0.3 + lun) + o, ARANCIO, L * 0.035)
			_robot(ci, cr, L * 0.19, ARANCIO, SCURO, PI / 4.0)
