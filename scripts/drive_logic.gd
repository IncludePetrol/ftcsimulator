class_name DriveLogic
extends RefCounted
## Replica ESATTA della logica di GuidaRobot.java (TeleOp "Guida Robot").
##
## Script puro: nessuna dipendenza dalla scena. Ogni ciclo si chiama step(input, dt)
## con i valori "grezzi" del gamepad come li vede l'SDK FTC:
##   left_x, left_y, right_x  in [-1, 1]  (asse Y: su = NEGATIVO, come gamepad1.left_stick_y)
##   lt, rt                   in [0, 1]
##   a, b                     bool
## Dopo step() si leggono left_power, right_power, pickup_power, stato, mode, ...
## L'unica aggiunta rispetto al Java e' rampa_attiva (interruttore didattico del simulatore):
## con rampa_attiva = true il comportamento e' identico al Java.

enum Mode { SLOW, NORMAL, FAST }

## Costanti del Java, con gli stessi nomi.
const DEFAULTS := {
	"SLOW_MAX": 0.30,
	"NORMAL_MAX": 0.60,
	"FAST_MAX": 1.00,
	"ACCEL_TIME": 2.0,
	"DECEL_TIME": 1.0,
	"CURVE_TIME": 0.5,
	"DEADZONE": 0.05,
	"CURVE_DEADZONE": 0.25,
	"SLOW_STOP_ZONE": 0.15,
	"TRIGGER_THRESHOLD": 0.5,
	"PICKUP_POWER": 1.0,
}

const STATO_FERMO := "fermo"
const STATO_DRITTO := "dritto"
const STATO_CURVA := "curva"
const STATO_ROTAZIONE := "rotazione sul posto"
const STATO_CONFLITTO := "CONFLITTO -> STOP"

var p: Dictionary = DEFAULTS.duplicate()
var rampa_attiva := true

# Comandi "addolciti" (salgono/scendono piano piano)
var speed := 0.0
var curve := 0.0
var spin := 0.0

var pickup_on := false
var mode: int = Mode.NORMAL
var last_mode: int = -1          # -1 = null nel Java (primo ciclo)
var stato := STATO_FERMO

# Uscite
var left_power := 0.0
var right_power := 0.0
var pickup_power := 0.0
var mode_changed := false        # true nel ciclo in cui la modalita' cambia
var rumble_ms := 0               # 150 quando il Java chiamerebbe gamepad1.rumble(150)
var led_color := Color(0, 1, 0)  # colore che il Java manda a gamepad1.setLedColor

# Valori intermedi (utili per test e telemetria)
var forward_in := 0.0
var curve_in := 0.0
var spin_in := 0.0
var max_speed := 0.6


func reset() -> void:
	speed = 0.0
	curve = 0.0
	spin = 0.0
	pickup_on = false
	mode = Mode.NORMAL
	last_mode = -1
	stato = STATO_FERMO
	left_power = 0.0
	right_power = 0.0
	pickup_power = 0.0
	mode_changed = false
	rumble_ms = 0


static func clip(v: float, lo: float, hi: float) -> float:
	# Range.clip dell'SDK FTC
	if v < lo:
		return lo
	if v > hi:
		return hi
	return v


## Deadzone "riscalata": sotto dz vale 0, oltre riparte da 0 e arriva a 1 a fine corsa.
static func deadzone(v: float, dz: float) -> float:
	if absf(v) < dz:
		return 0.0
	return signf(v) * (absf(v) - dz) / (1.0 - dz)


## Avvicina current a target di al massimo un passo per ciclo (vedi ramp() nel Java).
func ramp(current: float, target: float, dt: float) -> float:
	var speeding_up := absf(target) > absf(current) \
			and (current == 0.0 or signf(target) == signf(current))
	var max_step: float = dt / (p["ACCEL_TIME"] if speeding_up else p["DECEL_TIME"])
	return current + clip(target - current, -max_step, max_step)


func step(inp: Dictionary, dt: float) -> void:
	var lx: float = inp.get("left_x", 0.0)
	var ly: float = inp.get("left_y", 0.0)
	var rx: float = inp.get("right_x", 0.0)
	var lt: float = inp.get("lt", 0.0)
	var rt: float = inp.get("rt", 0.0)

	# ---------- PICK UP ----------
	if inp.get("a", false):
		pickup_on = true
	if inp.get("b", false):
		pickup_on = false
	pickup_power = p["PICKUP_POWER"] if pickup_on else 0.0

	# ---------- MODALITA' ----------
	if lt > p["TRIGGER_THRESHOLD"]:
		mode = Mode.SLOW
	elif rt > p["TRIGGER_THRESHOLD"]:
		mode = Mode.FAST
	else:
		mode = Mode.NORMAL

	match mode:
		Mode.SLOW:
			max_speed = p["SLOW_MAX"]
		Mode.FAST:
			max_speed = p["FAST_MAX"]
		_:
			max_speed = p["NORMAL_MAX"]

	mode_changed = false
	rumble_ms = 0
	if mode != last_mode:
		match mode:
			Mode.SLOW:
				led_color = Color(0, 0.4, 1)   # blu
			Mode.FAST:
				led_color = Color(1, 0, 0)     # rosso
			_:
				led_color = Color(0, 1, 0)     # verde
		if last_mode != -1:
			rumble_ms = 150
			mode_changed = true
		last_mode = mode

	# ---------- LETTURA JOYSTICK ----------
	if mode == Mode.SLOW:
		# Un solo joystick: SX
		var y := deadzone(-ly, p["DEADZONE"])
		if absf(-ly) < p["SLOW_STOP_ZONE"]:
			# Praticamente fermo: X = rotazione sul posto
			forward_in = 0.0
			curve_in = 0.0
			spin_in = deadzone(lx, p["DEADZONE"])
			stato = STATO_ROTAZIONE if spin_in != 0.0 else STATO_FERMO
		else:
			# In movimento: X = curva
			forward_in = y
			curve_in = deadzone(lx, p["CURVE_DEADZONE"])
			spin_in = 0.0
			stato = STATO_DRITTO if curve_in == 0.0 else STATO_CURVA
	else:
		forward_in = deadzone(-ly, p["DEADZONE"])      # su = positivo
		curve_in = deadzone(lx, p["CURVE_DEADZONE"])
		spin_in = deadzone(rx, p["DEADZONE"])
		if forward_in != 0.0 and spin_in != 0.0:
			# Avanti/indietro e rotazione insieme: non si puo', fermo
			forward_in = 0.0
			spin_in = 0.0
			stato = STATO_CONFLITTO
		elif spin_in != 0.0:
			stato = STATO_ROTAZIONE
		elif forward_in != 0.0:
			stato = STATO_DRITTO if curve_in == 0.0 else STATO_CURVA
		else:
			stato = STATO_FERMO

	# Limite di velocita' della modalita' attuale
	forward_in *= max_speed
	spin_in *= max_speed

	# ---------- RAMPE (protezione catena) ----------
	if rampa_attiva:
		speed = ramp(speed, forward_in, dt)
		spin = ramp(spin, spin_in, dt)
		var curve_step: float = dt / p["CURVE_TIME"]
		curve += clip(curve_in - curve, -curve_step, curve_step)
	else:
		# Solo simulatore: "Disattiva rampa (per vedere perche' serve)"
		speed = forward_in
		spin = spin_in
		curve = curve_in

	# ---------- MIX MOTORI ----------
	# La curva rallenta solo la ruota interna; quella esterna resta alla velocita' raggiunta.
	left_power = clip(speed * (1.0 + curve) + spin, -1.0, 1.0)
	right_power = clip(speed * (1.0 - curve) - spin, -1.0, 1.0)


# ---------- TELEMETRIA (stesse righe del Java) ----------

static func pct(v: float) -> String:
	return str(roundi(v * 100.0)) + "%"


func mode_banner() -> String:
	match mode:
		Mode.SLOW:
			return "SLOW - precisione (" + pct(p["SLOW_MAX"]) + ")"
		Mode.FAST:
			return "FAST - massima (" + pct(p["FAST_MAX"]) + ")"
		_:
			return "NORMALE (" + pct(p["NORMAL_MAX"]) + ")"


func mode_color() -> Color:
	match mode:
		Mode.SLOW:
			return Color("#3399FF")
		Mode.FAST:
			return Color("#FF3333")
		_:
			return Color("#33CC33")


func telemetry_lines() -> PackedStringArray:
	var out := PackedStringArray()
	out.append("Stato : " + stato)
	out.append("Velocita' : " + ("%5.2f" % speed))
	out.append("Curva : " + ("%5.2f" % curve))
	out.append("Rotazione : " + ("%5.2f" % spin))
	out.append("Motori : SX " + ("%5.2f" % left_power) + "  DX " + ("%5.2f" % right_power))
	out.append("Pick up : " + ("ACCESO (B per fermare)" if pickup_on else "spento (A per avviare)"))
	return out
