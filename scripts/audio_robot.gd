class_name AudioRobot
extends AudioStreamPlayer
## Suoni sintetizzati in tempo reale (nessun file audio esterno):
##  - ronzio dei 2 motori di trazione: frequenza dalla velocita' del rotore, volume dal carico
##    (corrente), con la "graniglia" del riduttore planetario;
##  - rullo del pick up;  - colpi sugli urti;  - scatto e rottura della catena.

const RATE := 22050.0

var robot: Robot
var volume := 0.8
var _gen: AudioStreamGeneratorPlayback
var _ph := [0.0, 0.0, 0.0, 0.0]
var _roll_ph := 0.0
var _noise_lp := 0.0
var _thud_t := 1.0
var _thud_amp := 0.0
var _snap_t := 1.0
var _clicks := 0.0
var _rng := RandomNumberGenerator.new()
var _f := [0.0, 0.0]
var _a := [0.0, 0.0]
var _roll_a := 0.0


func _ready() -> void:
	var s := AudioStreamGenerator.new()
	s.mix_rate = RATE
	s.buffer_length = 0.08
	stream = s
	play()
	_gen = get_stream_playback()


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
	# parametri target dai motori
	var tf := [0.0, 0.0]
	var ta := [0.0, 0.0]
	for s in 2:
		var w_wheel: float = absf(robot.omega_side[s])
		var w_rotor := w_wheel * robot.GEAR_RATIO * robot.CHAIN_RATIO
		tf[s] = w_rotor / TAU            # Hz del rotore (fino a ~100 Hz)
		var load: float = robot.motor_current[s] / robot.MOTOR_STALL_CURRENT
		ta[s] = clampf(w_wheel / robot.omega_free() * 0.6 + load * 0.5, 0.0, 1.0)
		if robot.power_left == 0.0 and s == 0 or robot.power_right == 0.0 and s == 1:
			ta[s] *= 0.35   # in folle: solo il rumore meccanico
	var roll_target := clampf(robot.roller_speed / 300.0, 0.0, 1.0)
	var vol := volume * 0.35
	for i in n:
		var smp := 0.0
		var k := 1.0 / 2000.0
		for s in 2:
			_f[s] += (tf[s] - _f[s]) * k
			_a[s] += (ta[s] - _a[s]) * k
			if _a[s] < 0.002:
				continue
			# sirena del motore (ingranaggi del planetario: armonica x 3 e x 12)
			_ph[s] = fmod(_ph[s] + _f[s] * 3.0 / RATE, 1.0)
			_ph[s + 2] = fmod(_ph[s + 2] + _f[s] * 12.0 / RATE, 1.0)
			var saw: float = 2.0 * _ph[s] - 1.0
			var gear: float = sin(_ph[s + 2] * TAU)
			smp += _a[s] * (0.18 * saw + 0.22 * gear)
		# rumore (spazzole + rotolamento sul foam)
		var noise := _rng.randf() * 2.0 - 1.0
		_noise_lp += (noise - _noise_lp) * 0.08
		smp += _noise_lp * (_a[0] + _a[1]) * 0.25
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
