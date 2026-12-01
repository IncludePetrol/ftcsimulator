class_name Punteggio
extends RefCounted
## Punteggio BIOBUZZ (Competition Manual TU01, sez. 10.5, Tabella 10-2 e 10-3).
##
##                                         AUTO  TELEOP
##   LEAVE                                  3      -
##   PARK (almeno in parte nella LOADING ZONE)  5      5
##   HIVE TIP                              20     20
##   POLLEN/NECTAR rimasti nella CELL in alto -    2   (a fine partita)
##   Bottom NECTAR Bonus (per FLOWER)       -      5
##   POLLEN/NECTAR in un FLOWER posseduto   -      2
##   POLLEN/NECTAR nel GARDEN               -      1   (a fine partita)
##   RP: SWARM (LEAVE+PARK >= 16), POLLINATOR 1 (>= 4 TIP), POLLINATOR 2 (>= 7 TIP),
##       WIN 3, TIE 1  (soglie degli eventi normali)

const P_LEAVE := 3
const P_PARK := 5
const P_TIP := 20
const P_CELLA := 2
const P_BOTTOM_NECTAR := 5
const P_FIORE := 2
const P_GIARDINO := 1
const SOGLIA_SWARM := 16
const SOGLIA_POLL1 := 4
const SOGLIA_POLL2 := 7

# Zone dai nastri del CAD (x, z)
const GIARDINO := {
	"rossa": Rect2(-1.8288, 1.73, 0.6288, 0.0988),
	"blu": Rect2(1.20, -1.8288, 0.6288, 0.0988),
}
const LOADING := {
	"rossa": Rect2(-1.8288, -1.18, 0.3288, 0.57),
	"blu": Rect2(1.50, 0.61, 0.3288, 0.57),
}

# Stato raccolto durante la partita (lo aggiorna sfide.gd)
var tip := {"rossa": {"auto": 0, "teleop": 0}, "blu": {"auto": 0, "teleop": 0}}
var leave := {"rossa": false, "blu": false}
var park_auto := {"rossa": false, "blu": false}
var park_teleop := {"rossa": false, "blu": false}


func reset() -> void:
	tip = {"rossa": {"auto": 0, "teleop": 0}, "blu": {"auto": 0, "teleop": 0}}
	leave = {"rossa": false, "blu": false}
	park_auto = {"rossa": false, "blu": false}
	park_teleop = {"rossa": false, "blu": false}


static func colore_nectar(e: Node) -> String:
	return "rossa" if e.has_meta("colore") and e.get_meta("colore") == "rosso" else "blu"


static func _in_rect(r: Rect2, p: Vector3, raggio: float) -> bool:
	return r.grow(raggio).has_point(Vector2(p.x, p.z))


## Robot almeno in parte nella zona (rettangolo dell'ingombro contro la zona)
static func robot_in_zona(angoli: Array[Vector2], r: Rect2) -> bool:
	for p in angoli:
		if r.has_point(p):
			return true
	# zona piu' piccola del robot: controllo anche il centro della zona
	var c := r.get_center()
	return Geometry2D.is_point_in_polygon(c, PackedVector2Array(angoli))


## Calcola il punteggio attuale di entrambe le alleanze.
func calcola(campo: Campo) -> Dictionary:
	var out := {}
	var elementi: Array = []
	for e in campo.elementi:
		if is_instance_valid(e) and not e.freeze:
			elementi.append(e)
	# FLOWER: proprietario = NECTAR piu' in alto nel volume; bonus = NECTAR piu' in basso
	var fiori_pt := {"rossa": 0, "blu": 0}
	var bonus_pt := {"rossa": 0, "blu": 0}
	var fiori_posseduti := {"rossa": 0, "blu": 0}
	for g in campo.info.get("fiori", {}):
		var b: Dictionary = campo.info["fiori"][g]
		var mn := Vector3(b["min"][0], b["min"][1], b["min"][2])
		var mx := Vector3(b["max"][0], b["max"][1], b["max"][2])
		var box := AABB(mn, mx - mn)
		var dentro := []
		for e in elementi:
			var r: float = (Campo.NECTAR_D if e.is_in_group("nectar") else Campo.POLLEN_D) / 2.0
			var p: Vector3 = e.global_position
			# almeno in parte nel volume tra anello medio e anello alto
			if p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z \
					and p.y + r > box.position.y and p.y - r < box.end.y:
				dentro.append(e)
		var nectar := dentro.filter(func(e): return e.is_in_group("nectar"))
		if nectar.is_empty():
			continue
		nectar.sort_custom(func(a, c): return a.global_position.y < c.global_position.y)
		var proprietario := colore_nectar(nectar[-1])
		fiori_posseduti[proprietario] += 1
		fiori_pt[proprietario] += P_FIORE * dentro.size()
		bonus_pt[colore_nectar(nectar[0])] += P_BOTTOM_NECTAR

	for al in ["rossa", "blu"]:
		var d := {}
		d["leave"] = P_LEAVE if leave[al] else 0
		d["park_auto"] = P_PARK if park_auto[al] else 0
		d["park_teleop"] = P_PARK if park_teleop[al] else 0
		var t: Dictionary = tip[al]
		d["tip_n"] = t["auto"] + t["teleop"]
		d["tip"] = P_TIP * d["tip_n"]
		var h: Hive = campo.hives.get(al)
		d["cella_n"] = h.elementi_in_cella_su(elementi).size() if h and not h.in_movimento() else 0
		d["cella"] = P_CELLA * d["cella_n"]
		d["fiori"] = fiori_pt[al]
		d["fiori_n"] = fiori_posseduti[al]
		d["bonus_nectar"] = bonus_pt[al]
		var gn := 0
		for e in elementi:
			var rr: float = (Campo.NECTAR_D if e.is_in_group("nectar") else Campo.POLLEN_D) / 2.0
			if _in_rect(GIARDINO[al], e.global_position, rr) and e.global_position.y < campo.tile_top + 0.12:
				gn += 1
		d["giardino_n"] = gn
		d["giardino"] = P_GIARDINO * gn
		d["auto"] = 0     # l'autonomo non si gioca
		d["totale"] = d["leave"] + d["park_auto"] + d["park_teleop"] + d["tip"] + d["cella"] \
				+ d["fiori"] + d["bonus_nectar"] + d["giardino"]
		out[al] = d
	for al in ["rossa", "blu"]:
		var d: Dictionary = out[al]
		var altra: Dictionary = out["blu" if al == "rossa" else "rossa"]
		var rp := 0
		d["rp_swarm"] = (d["leave"] + d["park_auto"] + d["park_teleop"]) >= SOGLIA_SWARM
		d["rp_poll1"] = d["tip_n"] >= SOGLIA_POLL1
		d["rp_poll2"] = d["tip_n"] >= SOGLIA_POLL2
		rp += int(d["rp_swarm"]) + int(d["rp_poll1"]) + int(d["rp_poll2"])
		if d["totale"] > altra["totale"]:
			rp += 3
		elif d["totale"] == altra["totale"]:
			rp += 1
		d["rp"] = rp
	return out
