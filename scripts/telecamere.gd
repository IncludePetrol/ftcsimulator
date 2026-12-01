class_name Telecamere
extends Camera3D
## Viste (BRIEF sez. 8): pilota (default), dietro al robot, dall'alto, libera (orbit).

const VISTE := ["pilota", "dietro", "alto", "libera"]
const NOMI := {"pilota": "Vista: pilota", "dietro": "Vista: dietro al robot", "alto": "Vista: dall'alto", "libera": "Vista: libera"}

var vista := "pilota"
var robot: Node3D
var lato := Vector3(-1, 0, 0)     # direzione dal centro verso l'ALLIANCE AREA
var posizione := "centro"
var _orbit_yaw := 0.8
var _orbit_pitch := 0.55
var _orbit_dist := 5.5
var _orbit_target := Vector3(0, 0.2, 0)
var _drag := false
var _follow_pos := Vector3.ZERO
var _inizializzata := false
var zoom := 1.0
const ZOOM := [1.0, 1.35, 1.8]
# Pilota: occhi a 1,70 m, in piedi 1,6 m dietro il perimetro (in fondo all'ALLIANCE AREA,
# un paio di passi indietro). Campo visivo di una persona che guarda (50° in verticale) e la
# testa che segue il robot da sola, con un po' di ritardo come farebbe lo sguardo.
const PILOTA_DIST := 1.6
const PILOTA_ALTEZZA := 1.70
const PILOTA_FOV := 50.0
const PILOTA_SGUARDO := 3.5      # rapidita' con cui la testa insegue il robot (1/s)


func zoom_successivo() -> String:
	var i := (ZOOM.find(zoom) + 1) % ZOOM.size()
	zoom = ZOOM[i]
	return "Zoom x%.2f" % zoom


func ricentra() -> void:
	_inizializzata = false
	zoom = 1.0


func prossima() -> String:
	vista = VISTE[(VISTE.find(vista) + 1) % VISTE.size()]
	_inizializzata = false
	return NOMI[vista]


func posto_pilota() -> Vector3:
	# ALLIANCE AREA: 97 in x 54 in fuori dal perimetro. Il pilota sta a meta' profondita',
	# a sinistra / centro / destra rispetto a chi guarda il campo.
	var dist := Campo.HALF + PILOTA_DIST
	var dx := lato.cross(Vector3.UP)    # "destra" del pilota che guarda il campo (-lato)
	var off := 0.0
	match posizione:
		"sinistra":
			off = 0.8
		"destra":
			off = -0.8
	return lato * dist + dx * off + Vector3(0, PILOTA_ALTEZZA, 0)


func _unhandled_input(ev: InputEvent) -> void:
	if vista != "libera":
		# rotella del mouse = zoom in tutte le viste (nella vista libera avvicina l'orbita)
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom = minf(zoom * 1.1, 3.0)
			elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom = maxf(zoom / 1.1, 1.0)
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT:
			_drag = ev.pressed
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_orbit_dist = maxf(0.6, _orbit_dist * 0.9)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_orbit_dist = minf(14.0, _orbit_dist * 1.1)
	elif ev is InputEventMouseMotion and _drag:
		_orbit_yaw -= ev.relative.x * 0.006
		_orbit_pitch = clampf(_orbit_pitch + ev.relative.y * 0.006, 0.05, 1.5)


func aggiorna(dt: float) -> void:
	if robot == null:
		return
	match vista:
		"pilota":
			fov = PILOTA_FOV / zoom
			var p := posto_pilota()
			global_position = p
			# sguardo sul robot, spostato un po' verso il centro del campo per vedere cosa c'e' davanti
			var mira := robot.global_position.lerp(Vector3(0, 0.3, 0), 0.2) + Vector3(0, 0.12, 0)
			if not _inizializzata:
				_follow_pos = mira
				_inizializzata = true
			_follow_pos = _follow_pos.lerp(mira, clampf(dt * PILOTA_SGUARDO, 0.0, 1.0))
			look_at(_follow_pos, Vector3.UP)
		"dietro":
			fov = 65.0 / zoom
			var fwd := -robot.global_transform.basis.z
			fwd.y = 0
			fwd = fwd.normalized()
			var target := robot.global_position - fwd * 1.0 + Vector3(0, 0.6, 0)
			if not _inizializzata:
				_follow_pos = target
				_inizializzata = true
			_follow_pos = _follow_pos.lerp(target, clampf(dt * 4.0, 0.0, 1.0))
			global_position = _follow_pos
			look_at(robot.global_position + fwd * 0.4 + Vector3(0, 0.1, 0), Vector3.UP)
		"alto":
			fov = 50.0 / zoom
			global_position = Vector3(0, 5.9, 0) + lato * 0.15
			# il pilota in basso sullo schermo: l'alto dello schermo punta lontano dal pilota
			look_at(Vector3.ZERO + lato * 0.15, -lato)
		"libera":
			fov = 55.0 / zoom
			if not _inizializzata:
				_orbit_target = Vector3(0, 0.2, 0)
				_inizializzata = true
			var off := Vector3(cos(_orbit_pitch) * sin(_orbit_yaw), sin(_orbit_pitch), cos(_orbit_pitch) * cos(_orbit_yaw)) * _orbit_dist
			global_position = _orbit_target + off
			look_at(_orbit_target, Vector3.UP)
