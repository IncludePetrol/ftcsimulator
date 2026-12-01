class_name Hive
extends Node
## Una HIVE (rossa o blu): bistabile, ruota attorno al perno in cima al telaio.
## Si ribalta quando nella CELL rivolta verso l'alto c'e' abbastanza peso.
##
## Taratura ufficiale (2026-2027 Event Field Setup Guide, prove di accettazione):
##   7 POLLEN -> NON si ribalta,  8 POLLEN -> si ribalta
##   3 NECTAR + 2 POLLEN -> NON si ribalta,  3 NECTAR + 3 POLLEN -> si ribalta
## Con 1 NECTAR = 1,67 POLLEN tutte e quattro le prove tornano con soglia 7,5.

signal ribaltata(colore: String)

const PESO_POLLEN := 1.0
const PESO_NECTAR := 1.67
const DURATA := 0.9            # s: rotazione frenata dagli smorzatori Blumotion

var colore := "rossa"
var nodo: Node3D               # nodo del glb, origine nel perno
var celle: Array[AABB] = []    # nel riferimento del nodo (prima di ruotare)
var soglia := 7.5
var _base: Basis
var _theta := 0.0              # rotazione tra le due posizioni stabili (attorno a X locale)
var _pos := 0                  # 0 = posizione del CAD, 1 = ribaltata
var _angolo := 0.0
var _anim_t := -1.0
var _da := 0.0
var _a := 0.0
var _sopra_t := 0.0
var carico_su := 0.0           # peso attuale nella CELL in alto (POLLEN equivalenti)
var corpi: Array[AnimatableBody3D] = []   # collisioni della HIVE (si muovono con lei)
var elementi_su := 0


func configura(n: Node3D, col: String, box: Array) -> void:
	nodo = n
	colore = col
	_base = n.transform.basis
	# Il motore fisico non segue da solo la rotazione del nodo padre: i corpi di collisione
	# diventano "top level" e li muovo io a ogni passo di fisica (vedi _sincronizza_corpi).
	for c in n.find_children("*", "AnimatableBody3D", true, false):
		var ab := c as AnimatableBody3D
		var g := ab.global_transform
		ab.top_level = true
		ab.global_transform = g
		corpi.append(ab)
	for b in box:
		var mn := Vector3(b["min"][0], b["min"][1], b["min"][2])
		var mx := Vector3(b["max"][0], b["max"][1], b["max"][2])
		celle.append(AABB(mn, mx - mn).grow(-0.015))
	# angolo tra le due posizioni stabili: la cella in alto deve finire dove sta, specchiata,
	# quella in basso (stessa altezza, dall'altra parte del perno)
	var su := cella_su_locale()
	var giu := 1 - su
	var a := celle[su].get_center()
	var b2 := celle[giu].get_center()
	var target := Vector2(b2.y, -b2.z)
	_theta = atan2(target.y, target.x) - atan2(a.z, a.y)
	_theta = wrapf(_theta, -PI, PI)


func cella_su_locale() -> int:
	# indice della cella piu' alta nella posizione attuale
	var r := Basis(Vector3.RIGHT, _angolo)
	return 0 if (r * celle[0].get_center()).y > (r * celle[1].get_center()).y else 1


func in_movimento() -> bool:
	return _anim_t >= 0.0


## Elementi nella CELL rivolta in alto (corpi rigidi POLLEN/NECTAR).
## inv * posizione da' le coordinate nel riferimento della mesh, cioe' quelle del CAD,
## qualunque sia la rotazione attuale: le AABB delle celle restano valide.
func elementi_in_cella_su(elementi: Array) -> Array:
	var out := []
	if nodo == null:
		return out
	var inv := nodo.global_transform.affine_inverse()
	var box := celle[cella_su_locale()]
	for e in elementi:
		if not is_instance_valid(e) or e.freeze:
			continue
		if box.has_point(inv * e.global_position):
			out.append(e)
	return out


func _sincronizza_corpi() -> void:
	var g := nodo.global_transform
	for ab in corpi:
		ab.global_transform = g


func aggiorna(dt: float, elementi: Array) -> void:
	if nodo == null:
		return
	_sincronizza_corpi()
	if in_movimento():
		_anim_t += dt
		var k := clampf(_anim_t / DURATA, 0.0, 1.0)
		# parte lenta (squilibrio), accelera, gli smorzatori frenano l'arrivo
		var e := k * k * (3.0 - 2.0 * k)
		_angolo = lerpf(_da, _a, e)
		nodo.transform.basis = _base * Basis(Vector3.RIGHT, _angolo)
		if k >= 1.0:
			_anim_t = -1.0
			ribaltata.emit(colore)
		return
	var dentro := elementi_in_cella_su(elementi)
	carico_su = 0.0
	elementi_su = dentro.size()
	for e in dentro:
		carico_su += PESO_NECTAR if e.is_in_group("nectar") else PESO_POLLEN
	if carico_su >= soglia:
		_sopra_t += dt
		if _sopra_t > 0.25:
			_ribalta()
	else:
		_sopra_t = 0.0


func _ribalta() -> void:
	_sopra_t = 0.0
	_da = _angolo
	_pos = 1 - _pos
	_a = _theta if _pos == 1 else 0.0
	_anim_t = 0.0


func reset() -> void:
	_pos = 0
	_angolo = 0.0
	_anim_t = -1.0
	_sopra_t = 0.0
	if nodo:
		nodo.transform.basis = _base
		_sincronizza_corpi()
