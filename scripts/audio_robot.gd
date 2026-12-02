class_name AudioRobot
extends AudioStreamPlayer
## Suoni del robot sintetizzati in tempo reale (nessun file audio esterno).
## La trazione (motoriduttori, catena, ruote sul foam) e' in SintesiTrazione; qui il resto:
## rullo del pick up, volano, lancio, urti, rottura della catena.

const RATE := 24000.0
## Guadagno dei suoni del robot; il volume lo regola il bus "Motori" (Opzioni -> Audio).
const GUADAGNO := 0.6

var robot: Robot
var _gen: AudioStreamGeneratorPlayback
var _rng := RandomNumberGenerator.new()
var _noise_lp := 0.0
var _thud_t := 1.0
var _thud_amp := 0.0
var _snap_t := 1.0
var _clicks := 0.0
var _roll_ph := 0.0
var _roll_a := 0.0
var _trazione := SintesiTrazione.new()

func _ready() -> void:
	var s := AudioStreamGenerator.new()
	s.mix_rate = RATE
	s.buffer_length = 0.1
	stream = s
	play()
	_gen = get_stream_playback()
	_usa_palestra.call_deferred()


## Bus "Motori": ha il suo volume e finisce nella "palestra" (riverbero) con gli altri suoni.
func _usa_palestra() -> void:
	if AudioServer.get_bus_index("Motori") >= 0:
		bus = "Motori"


func urto(v: float) -> void:
	_thud_t = 0.0
	_thud_amp = clampf(v * 0.6, 0.15, 0.9)


func catena() -> void:
	_snap_t = 0.0


var _lancio_t := 1.0
var _vol_ph := 0.0
var _vol_a := 0.0


func lancio() -> void:
	_lancio_t = 0.0


func _process(_dt: float) -> void:
	if _gen == null or robot == null:
		return
	var n := _gen.get_frames_available()
	if n <= 0:
		return
	# stato dei motori per la sintesi della trazione
	for s in 2:
		var w_wheel: float = absf(robot.omega_side[s])
		_trazione.giri[s] = w_wheel * robot.GEAR_RATIO * robot.CHAIN_RATIO / TAU
		_trazione.carico[s] = clampf(robot.motor_current[s] / robot.MOTOR_STALL_CURRENT, 0.0, 1.0)
		_trazione.alimentato[s] = (robot.power_left if s == 0 else robot.power_right) != 0.0
		_trazione.v_ruota[s] = robot.omega_side[s] * robot.wheel_radius
	_trazione.v_suolo = Vector2(robot.linear_velocity.x, robot.linear_velocity.z).length()
	var roll_target := clampf(robot.roller_speed / 300.0, 0.0, 1.0)
	var vol := GUADAGNO
	var k := 1.0 / 1600.0
	var dt := 1.0 / RATE
	var trazione := _trazione.genera(n)
	for i in n:
		var smp := trazione[i]
		var noise := _rng.randf() * 2.0 - 1.0
		_noise_lp += (noise - _noise_lp) * 0.08
		# rullo intake
		_roll_a += (roll_target - _roll_a) * k
		if _roll_a > 0.002:
			_roll_ph = fmod(_roll_ph + (180.0 + 320.0 * _roll_a) / RATE, 1.0)
			smp += _roll_a * (0.12 * sin(_roll_ph * TAU) + 0.18 * _noise_lp)
		# volano del lanciatore: sibilo che sale con i giri
		_vol_a += (robot.volano - _vol_a) * k
		if _vol_a > 0.01:
			_vol_ph = fmod(_vol_ph + (60.0 + 260.0 * _vol_a) / RATE, 1.0)
			smp += _vol_a * 0.1 * (sin(_vol_ph * TAU) + 0.3 * sin(_vol_ph * TAU * 3.0))
		# lancio: "thump" della pallina schiacciata dal volano
		if _lancio_t < 0.12:
			smp += 0.5 * exp(-_lancio_t * 40.0) * (sin(_lancio_t * TAU * 140.0) + 0.5 * noise)
			_lancio_t += 1.0 / RATE
		# urto: colpo grave smorzato
		if _thud_t < 0.35:
			var e := exp(-_thud_t * 22.0)
			smp += _thud_amp * e * (sin(_thud_t * TAU * 85.0) + 0.6 * noise * exp(-_thud_t * 60.0))
			_thud_t += 1.0 / RATE
		# catena: schiocco secco + sferragliare delle maglie
		if _snap_t < 0.6:
			var e2 := exp(-_snap_t * 9.0)
			var crack := noise * exp(-_snap_t * 120.0) * 1.2
			_clicks += 1.0 / RATE
			var clk := 0.0
			if fmod(_clicks, 0.03 + 0.02 * _snap_t) < 0.002:
				clk = 0.5 * e2
			smp += crack + clk * noise
			_snap_t += 1.0 / RATE
		smp = clampf(smp * vol, -1.0, 1.0)
		_gen.push_frame(Vector2(smp, smp))
