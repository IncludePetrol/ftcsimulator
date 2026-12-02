class_name Robot
extends RigidBody3D
## Robot StarterBot goBILDA 2026-2027: 6WD drop-center, 2 motori 5203 19.2:1 (uno per lato)
## che muovono 3 ruote per lato con catena in plastica, + motore pick up.
##
## Modello fisico (BRIEF sez. 6.1):
##  - telaio RigidBody3D (Jolt) con massa reale, centro di massa basso, inerzia da box;
##  - 6 ruote a raycast con sospensione "foam" (le piastrelle si comprimono di ~2 mm);
##  - piastre drop-center da 2 mm: le omni anteriori sono 2 mm piu' alte; con il foam che
##    cede il robot appoggia su 6 ruote ma dondola davvero in frenata/accelerazione;
##  - per lato (dal CAD): motore -> 30T:30T -> ruota posteriore -> catena 10T-10T -> ruota
##    centrale. Le due Hogback condividono la velocita' angolare e l'inerzia del motore
##    riflessa nel riduttore; le omni anteriori NON hanno pignone: girano libere;
##  - motore DC: coppia = T_stall * (p - w / w_free); in FLOAT a p = 0 nessuna coppia;
##  - attrito con le piastrelle risolto a impulsi (sequential impulses) con limite mu*N
##    (cerchio d'attrito): Hogback aderenti di lato, omni quasi libere di lato;
##  - catena: si rompe solo se la potenza sale da 0 a 100% in meno di TEMPO_MIN_CATENA
##    (0,5 s): con la rampa del codice (ACCEL_TIME = 2 s) non si rompe mai.
##
## Convenzioni: avanti = -Z locale, destra = +X, su = +Y.

signal urto(velocita: float)
signal catena_rotta(lato: String)
signal pollen_raccolta(n: int)

# ---------------- Dati del motore goBILDA 5203 Yellow Jacket 19.2:1 (12 V) ----------------
const MOTOR_STALL_TORQUE := 2.45      # N*m all'albero d'uscita (24.3 kg*cm)
const MOTOR_FREE_RPM := 312.0
const MOTOR_STALL_CURRENT := 9.2      # A
const MOTOR_ROTOR_INERTIA := 1.0e-5   # kg*m^2 del rotore (stima), riflessa x 19.2^2
const GEAR_RATIO := 19.2
const CHAIN_RATIO := 1.0              # 30T -> 30T sull'asse posteriore, catena 10T-10T verso il centrale: 1:1
const FREE_WHEEL_I := 1.4e-4          # kg*m^2 di una ruota libera (omni 96 mm con rulli)

# ---------------- Geometria (dal CAD dello StarterBot, vedi robot_cad.gd) ----------------
var wheel_radius := 0.048             # Hogback / omni 96 mm
var wheel_x := 0.1725                 # meta' carreggiata (centro ruota dal centro robot), m
var wheel_z := [-0.144, 0.0, 0.144]   # posizione delle 3 ruote lungo il robot (avanti = -Z)
var drop_center := 0.002              # le ruote centrali sono 2 mm piu' basse
var omni_front := true                # le omni sono sull'asse anteriore (dal CAD)
var wheel_width := 0.03
## Ruote dal CAD: [{lato, idx, centro: Vector3 locale, omni, motrice}]. Se vuoto: geometria di default.
var wheel_defs: Array = []
var ingombro := Vector3(0.427, 0.305, 0.48)
var baricentro := Vector3(0, 0.09, 0)

# ---------------- Parametri fisici ----------------
var vmax := 1.568                     # m/s a potenza 1 (si tara col robot vero)
var mu_hogback := 1.0                 # mu su foam (longitudinale e laterale)
var mu_omni_long := 0.9
var mu_omni_lat := 0.07               # rulli liberi
## Rigidezza di deriva delle Hogback sul foam (forza laterale per radiante di deriva, divisa
## per il carico): la gomma non e' un vincolo rigido, cede lateralmente in proporzione alla
## forza. Cosi' anche una piccola differenza di potenza tra i lati fa girare il robot.
var rigidezza_deriva := 2.0           # 1/rad  (F_lat = rigidezza * N * angolo di deriva)
const OMNI_RULLI_C := 15.0            # N*s/m: resistenza laterale dei rullini dell'omni
const V_DERIVA_MIN := 0.25            # m/s: sotto questa velocita' la deriva si misura come slittamento
var foam_k := 6000.0                  # N/m per ruota (foam EVA delle piastrelle)
var foam_c := 90.0                    # N*s/m
var rolling_resistance := 0.012       # coefficiente di rotolamento su foam
var gearbox_friction := 0.035         # N*m (attrito interno riduttore, FLOAT)
var gearbox_viscous := 0.0015         # N*m*s/rad
var tempo_min_catena := 0.5          # s: rampa 0-100% piu' rapida di cosi' = catena rotta
var rottura_catena := true

# ---------------- Ingressi dalla logica ----------------
var power_left := 0.0
var power_right := 0.0
var pickup_power := 0.0

# ---------------- Stato ----------------
var omega_side := [0.0, 0.0]          # rad/s ruote [sx, dx]
var wheel_angle := [0.0, 0.0]
var chain_ok := [true, true]
var chain_stress := [0.0, 0.0]
var chain_over_time := [0.0, 0.0]
var power_ref := [0.0, 0.0]           # potenza filtrata (~0,1 s) per riconoscere gli strappi
var motor_current := [0.0, 0.0]
var motor_torque := [0.0, 0.0]
var free_wheel_omega := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]  # ruote libere a catena rotta
var free_wheel_angle := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
var wheel_contact := []               # per ruota: bool
var wheel_load := []                  # N per ruota
var wheel_compression := []
var roller_speed := 0.0               # rad/s rulli intake
var roller_reverse := false           # L1 tenuto: i rulli girano al contrario (espelle)
var volano_on := false                # lanciatore acceso (quadrato / X)
var gecko_on := false                 # Gecko 72 mm laterali (L1 accende/spegne)
var volano := 0.0                     # velocita' del volano 0..1
var roller_angle := 0.0
var pollen_dentro := 0
var capacita_pollen := 0              # 0 = infinita
var impact_speed := 0.0
var bump_cooldown := 0.0
var bumps := 0
var bloccato := false                 # fine sfida: motori a 0
var _wheels: Array = []               # [{side, idx, pos(Vector3 locale), omni}]
var _prev_velocity := Vector3.ZERO
var _exclude: Array[RID] = []

# Nodo grafico (impostato da robot_cad.gd)
var visual: Node3D


func _ready() -> void:
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.35   # alluminio/policarbonato contro le pareti
	# "assorbente": il rimbalzo si sottrae a quello dell'altro corpo (Godot/Jolt sommano i due).
	# Robot-parete ~0,13, robot-palla ~0,23: la palla colpita parte in avanti, il robot quasi
	# non rimbalza dai muri.
	physics_material_override.bounce = 0.12
	physics_material_override.absorbent = true
	_build_wheels()
	_exclude = [get_rid()]


func configura_massa(m: float) -> void:
	mass = m
	# Inerzia da box ~0,45 x 0,15 x 0,40 m (BRIEF 6.1)
	var a := 0.45
	var h := 0.15
	var b := 0.40
	inertia = Vector3(m * (h * h + b * b) / 12.0, m * (a * a + b * b) / 12.0, m * (a * a + h * h) / 12.0)
	center_of_mass = baricentro   # stimato dal CAD (volumi x densita' + batteria + Control Hub)


func _build_wheels() -> void:
	_wheels.clear()
	wheel_contact.clear()
	wheel_load.clear()
	wheel_compression.clear()
	if not wheel_defs.is_empty():
		for d in wheel_defs:
			_wheels.append({"side": d["lato"], "idx": d["idx"], "pos": d["centro"], "omni": d["omni"], "driven": d["motrice"]})
			wheel_contact.append(false)
			wheel_load.append(0.0)
			wheel_compression.append(0.0)
		return
	for side in 2:
		var sx := -wheel_x if side == 0 else wheel_x
		for i in 3:
			var z: float = wheel_z[i]
			var drop := drop_center if i == 1 else 0.0
			var is_front := i == 0
			var omni := (is_front and omni_front) or (i == 2 and not omni_front)
			_wheels.append({
				"side": side, "idx": i,
				"pos": Vector3(sx, wheel_radius - drop, z),
				"omni": omni, "driven": not omni,
			})
			wheel_contact.append(false)
			wheel_load.append(0.0)
			wheel_compression.append(0.0)


func reset_stato() -> void:
	omega_side = [0.0, 0.0]
	chain_ok = [true, true]
	chain_stress = [0.0, 0.0]
	chain_over_time = [0.0, 0.0]
	power_ref = [0.0, 0.0]
	free_wheel_omega = [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	roller_speed = 0.0
	pollen_dentro = 0
	bumps = 0
	bump_cooldown = 0.0
	power_left = 0.0
	power_right = 0.0
	pickup_power = 0.0
	roller_reverse = false
	volano_on = false
	volano = 0.0
	gecko_on = false
	bloccato = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func side_inertia() -> float:
	# rotore riflesso attraverso il riduttore + 2 Hogback (~0,07 kg, r 48 mm) + catena/ingranaggi
	var rotor := MOTOR_ROTOR_INERTIA * GEAR_RATIO * GEAR_RATIO / (CHAIN_RATIO * CHAIN_RATIO)
	var wheels := 2.0 * 0.5 * 0.07 * wheel_radius * wheel_radius
	return rotor + wheels + 2.0e-4


func omega_free() -> float:
	# velocita' angolare della ruota a vuoto, tarata da VMAX
	return vmax / wheel_radius


func wheel_speed(side: int) -> float:
	return omega_side[side] * wheel_radius


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	var xf := state.transform
	var basis := xf.basis
	var up := basis.y
	var com := xf.origin + state.center_of_mass
	var v := state.linear_velocity
	var w := state.angular_velocity
	var inv_m := state.inverse_mass
	var inv_i := state.inverse_inertia_tensor
	var space := state.get_space_state()

	var powers := [power_left, power_right]
	if bloccato:
		powers = [0.0, 0.0]

	# ---------- 1. Motori + catena (coppia esplicita sulla velocita' del lato) ----------
	var i_side := side_inertia()
	var wf := omega_free()
	for s in 2:
		var p: float = powers[s]
		var om: float = omega_side[s]
		var tau := 0.0
		if p != 0.0:
			# Motore DC: coppia lineare con la velocita'
			tau = MOTOR_STALL_TORQUE * CHAIN_RATIO * (p - om / wf)
		motor_torque[s] = tau
		motor_current[s] = absf(tau) / (MOTOR_STALL_TORQUE * CHAIN_RATIO) * MOTOR_STALL_CURRENT
		# Carico della catena (indicativo, BRIEF 6.3): |p - v_lato / vmax|. La rottura NON dipende
		# da qui ma dalla rapidita' della rampa: vedi strappa_catena(), chiamata da main.gd.
		var sx := -wheel_x if s == 0 else wheel_x
		var side_pt := xf.origin + basis.x * sx - com
		var v_lato := (v + w.cross(side_pt)).dot(-basis.z)
		chain_stress[s] = absf(p - v_lato / vmax) if p != 0.0 else 0.0
		# Il motore resta sempre collegato alla ruota posteriore (ingranaggi 30T-30T): con la
		# catena rotta perde solo la ruota centrale, che va in folle.
		var fr := gearbox_friction + gearbox_viscous * absf(om)
		var new_om := om + tau * dt / i_side
		# attrito del riduttore: si oppone al moto senza invertirlo
		var dfr := fr * dt / i_side
		if absf(new_om) <= dfr:
			new_om = 0.0
		else:
			new_om -= signf(new_om) * dfr
		omega_side[s] = new_om

	# ---------- 2. Contatti ruota-piastrella (raycast) + sospensione foam ----------
	var n_w := _wheels.size()
	var contacts := []
	contacts.resize(n_w)
	for k in n_w:
		var wh: Dictionary = _wheels[k]
		var hub: Vector3 = xf * wh["pos"]
		var from := hub + up * 0.06
		var to := hub - up * (wheel_radius + 0.02)
		var q := PhysicsRayQueryParameters3D.create(from, to, 1, _exclude)
		var hit := space.intersect_ray(q)
		contacts[k] = null
		wheel_contact[k] = false
		wheel_load[k] = 0.0
		wheel_compression[k] = 0.0
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		if n.dot(up) < 0.5:
			continue   # parete: le ruote non "salgono" sui muri
		var cp: Vector3 = hit["position"]
		var d: float = (hub - cp).dot(up)
		var comp: float = wheel_radius - d
		if comp <= 0.0:
			continue
		var r: Vector3 = cp - com
		var vc: Vector3 = v + w.cross(r)
		var vn: float = vc.dot(n)
		var fn: float = foam_k * comp - foam_c * vn
		if fn <= 0.0:
			continue
		# impulso normale (sospensione)
		var jn: Vector3 = n * fn * dt
		v += jn * inv_m
		w += inv_i * r.cross(jn)
		# assi della ruota proiettati sul piano di contatto
		var fwd := -basis.z
		var f_t := (fwd - n * fwd.dot(n)).normalized()
		var l_t := n.cross(f_t).normalized()
		var rf := r.cross(f_t)
		var rl := r.cross(l_t)
		var k_f := inv_m + rf.dot(inv_i * rf)
		var k_l := inv_m + rl.dot(inv_i * rl)
		var omni: bool = wh["omni"]
		# compliance laterale (vincolo "morbido"): F = -c * v_lat, c = rigidezza*N/|v_long|
		var gamma := 0.0
		if not omni:
			var v_long := absf(vc.dot(f_t))
			var c_lat := rigidezza_deriva * fn / maxf(v_long, V_DERIVA_MIN)
			gamma = 1.0 / (c_lat * dt)
		else:
			# rulli dell'omni: solo l'attrito viscoso dei cuscinetti dei rullini
			gamma = 1.0 / (OMNI_RULLI_C * dt)
		contacts[k] = {
			"gamma": gamma,
			"r": r, "f": f_t, "l": l_t, "kf": k_f, "kl": k_l, "N": fn,
			"mu_f": (mu_omni_long if omni else mu_hogback),
			"mu_l": (mu_omni_lat if omni else mu_hogback),
			"jf": 0.0, "jl": 0.0, "side": wh["side"], "idx": wh["idx"],
			# ruota posteriore (idx 2): ingranaggi dal motore; centrale (idx 1): catena 10T-10T
			"coupled": wh["driven"] and (chain_ok[wh["side"]] or wh["idx"] == 2),
		}
		wheel_contact[k] = true
		wheel_load[k] = fn
		wheel_compression[k] = comp

	# ---------- 3. Attrito (sequential impulses, cerchio d'attrito) ----------
	var R := wheel_radius
	for _iter in 6:
		for k in n_w:
			var c = contacts[k]
			if c == null:
				continue
			var s: int = c["side"]
			var idx: int = c["idx"]
			var r: Vector3 = c["r"]
			var vc := v + w.cross(r)
			var jmax: float = c["mu_f"] * c["N"] * dt
			var jlmax: float = c["mu_l"] * c["N"] * dt
			# --- longitudinale: ruota legata alla catena del suo lato ---
			var rim: float
			var k_wheel: float
			if c["coupled"]:
				rim = omega_side[s] * R
				k_wheel = R * R / i_side
			else:
				rim = free_wheel_omega[s][idx] * R
				k_wheel = R * R / FREE_WHEEL_I
			var rel_f: float = vc.dot(c["f"]) - rim
			var dj: float = -rel_f / (c["kf"] + k_wheel)
			# --- laterale ---
			var rel_l: float = vc.dot(c["l"])
			var old_f: float = c["jf"]
			var old_l: float = c["jl"]
			var gam: float = c["gamma"]
			var djl: float = -(rel_l + gam * old_l) / (c["kl"] + gam)
			var nf := old_f + dj
			var nl := old_l + djl
			# rulli omni: resistenza laterale debole e separata
			if c["mu_l"] < c["mu_f"] * 0.5:
				nf = clampf(nf, -jmax, jmax)
				nl = clampf(nl, -jlmax, jlmax)
			else:
				var mag := sqrt(nf * nf + nl * nl)
				if mag > jmax and mag > 0.0:
					nf *= jmax / mag
					nl *= jmax / mag
			dj = nf - old_f
			djl = nl - old_l
			c["jf"] = nf
			c["jl"] = nl
			var imp: Vector3 = c["f"] * dj + c["l"] * djl
			v += imp * inv_m
			w += inv_i * r.cross(imp)
			if c["coupled"]:
				omega_side[s] -= dj * R / i_side
			else:
				free_wheel_omega[s][idx] -= dj * R / FREE_WHEEL_I

	# resistenza al rotolamento (foam) sulle ruote
	for k in n_w:
		var c = contacts[k]
		if c == null:
			continue
		var s: int = c["side"]
		var rr: float = rolling_resistance * c["N"] * R * dt
		if c["coupled"]:
			var o: float = omega_side[s]
			var d := rr / i_side
			omega_side[s] = 0.0 if absf(o) <= d else o - signf(o) * d
		else:
			var idx: int = c["idx"]
			var o2: float = free_wheel_omega[s][idx]
			var d2 := rr / FREE_WHEEL_I
			free_wheel_omega[s][idx] = 0.0 if absf(o2) <= d2 else o2 - signf(o2) * d2

	state.linear_velocity = v
	state.angular_velocity = w

	# ---------- 4. Urti (contatti con oggetti statici) ----------
	bump_cooldown -= dt
	var dv := (_prev_velocity - v).length()
	var hit_static := false
	for ci in state.get_contact_count():
		var obj := state.get_contact_collider_object(ci)
		if obj is StaticBody3D:
			hit_static = true
			break
	if hit_static:
		var vn_imp := 0.0
		for ci in state.get_contact_count():
			var obj := state.get_contact_collider_object(ci)
			if obj is StaticBody3D:
				var nrm := state.get_contact_local_normal(ci)
				vn_imp = maxf(vn_imp, -_prev_velocity.dot(nrm))
		if bump_cooldown <= 0.0 and vn_imp > 0.3:
			bumps += 1
			bump_cooldown = 0.7
			urto.emit(vn_imp)
	_prev_velocity = v

	# ---------- 5. Animazioni (angoli ruote, rulli) ----------
	for s in 2:
		wheel_angle[s] = fmod(wheel_angle[s] + omega_side[s] * dt, TAU)
		for idx in 3:
			free_wheel_angle[s][idx] = fmod(free_wheel_angle[s][idx] + free_wheel_omega[s][idx] * dt, TAU)
	# rulli: accelerano/rallentano in ~0,2 s
	var roller_target := pickup_power * 117.0 / 60.0 * TAU * 5.0   # 117 RPM x 100T/20T
	if roller_reverse:
		roller_target = -117.0 / 60.0 * TAU * 5.0
	# volano del lanciatore: va a regime in ~0,6 s, si ferma per inerzia in ~2 s
	var vt := 1.0 if (volano_on and not bloccato) else 0.0
	volano += (vt - volano) * clampf(dt / (0.3 if vt > volano else 1.0), 0.0, 1.0)
	if bloccato:
		roller_target = 0.0
	roller_speed += (roller_target - roller_speed) * clampf(dt / 0.2 * 3.0, 0.0, 1.0)
	roller_angle = fmod(roller_angle + roller_speed * dt, TAU)


## Strappo: la potenza e' salita troppo in fretta. Cede il lato piu' carico.
func strappa_catena() -> void:
	if not rottura_catena:
		return
	var s := 0 if chain_stress[0] >= chain_stress[1] else 1
	if not chain_ok[s]:
		s = 1 - s
	if not chain_ok[s]:
		return
	chain_ok[s] = false
	var om: float = omega_side[s]
	free_wheel_omega[s] = [om, om, om]
	catena_rotta.emit("sinistro" if s == 0 else "destro")


## Velocita' del robot lungo il suo asse (m/s, + avanti)
func velocita_avanti() -> float:
	return linear_velocity.dot(-global_transform.basis.z)


func wheel_visual_angle(side: int, idx: int) -> float:
	var driven := true
	for w in _wheels:
		if w["side"] == side and w["idx"] == idx:
			driven = w["driven"]
	if driven and chain_ok[side]:
		return wheel_angle[side]
	return free_wheel_angle[side][idx]


func pieno() -> bool:
	return capacita_pollen > 0 and pollen_dentro >= capacita_pollen
