class_name AudioRobot
extends AudioStreamPlayer
## Suoni del robot sintetizzati in tempo reale (nessun file audio esterno).
##
## Trazione (2 motori goBILDA 5203, riduttore planetario 19.2:1), come suona davvero:
##  - FISCHIO DEGLI INGRANAGGI: il suono che si sente di piu'. Il primo stadio del planetario
##    ingrana ~13 denti per giro del rotore (fino a ~1,3 kHz a piena velocita'), il secondo ~4,3
##    (~430 Hz); il volume sale col CARICO (corrente), non solo con la velocita';
##  - spazzole/collettore: fruscio a banda stretta che segue i giri del rotore;
##  - catena 10T e ruote sul foam: ticchettio dei denti e rombo basso del rotolamento;
##  - i due motori non sono mai identici (leggermente stonati tra loro).
## Poi: rullo del pick up, volano, lancio, urti, rottura della catena.

const RATE := 24000.0

var robot: Robot
var volume := 0.8
var _gen: AudioStreamGeneratorPlayback
var _rng := RandomNumberGenerator.new()
var _noise_lp := 0.0
var _thud_t := 1.0
var _thud_amp := 0.0
var _snap_t := 1.0
var _clicks := 0.0
var _roll_ph := 0.0
var _roll_a := 0.0
# stato per motore [sx, dx]
var _f := [0.0, 0.0]          # giri rotore (Hz), filtrati
var _a := [0.0, 0.0]          # volume fischio
var _b := [0.0, 0.0]          # volume spazzole
var _ph1 := [0.0, 0.0]
var _ph2 := [0.0, 0.0]
var _ph3 := [0.0, 0.0]
var _bp := [[0.0, 0.0], [0.0, 0.0]]   # filtro passa-banda (low, band) delle spazzole
var _dente := [0.0, 0.0]      # fase dei denti della catena
var _tick := [0.0, 0.0]
var _rumble := 0.0
var _rumble_a := 0.0
const STONATURA := [1.0, 1.013]

func _ready() -> void:
	var s := AudioStreamGenerator.new()
	s.mix_rate = RATE
	s.buffer_length = 0.1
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
	var tb := [0.0, 0.0]
	var tdente := [0.0, 0.0]
	var wf: float = robot.omega_free()
	for s in 2:
		var w_wheel: float = absf(robot.omega_side[s])
		var w_rotor := w_wheel * robot.GEAR_RATIO * robot.CHAIN_RATIO
		tf[s] = w_rotor / TAU * STONATURA[s]          # Hz del rotore (fino a ~100 Hz)
		var load := clampf(robot.motor_current[s] / robot.MOTOR_STALL_CURRENT, 0.0, 1.0)
		var vel := clampf(w_wheel / wf, 0.0, 1.0)
		var alimentato: bool = (robot.power_left if s == 0 else robot.power_right) != 0.0
		# fischio: c'e' appena gira, sale molto col carico; in folle e' molto piu' debole
		ta[s] = (0.30 * sqrt(vel) + 0.9 * pow(load, 0.6)) * (1.0 if alimentato else 0.3)
		tb[s] = (0.5 * vel + 0.6 * load) * (1.0 if alimentato else 0.4)
		tdente[s] = w_wheel / TAU * 10.0                # denti della catena al secondo
	var v_suolo: float = Vector2(robot.linear_velocity.x, robot.linear_velocity.z).length()
	var rumble_target := clampf(v_suolo / 1.6, 0.0, 1.0)
	var roll_target := clampf(robot.roller_speed / 300.0, 0.0, 1.0)
	var vol := volume * 0.42
	var k := 1.0 / 1600.0
	var dt := 1.0 / RATE
	for i in n:
		var smp := 0.0
		var noise := _rng.randf() * 2.0 - 1.0
		_noise_lp += (noise - _noise_lp) * 0.08
		for s in 2:
			_f[s] += (tf[s] - _f[s]) * k
			_a[s] += (ta[s] - _a[s]) * k
			_b[s] += (tb[s] - _b[s]) * k
			if _a[s] < 0.003 and _b[s] < 0.003:
				continue
			var f: float = _f[s] * (1.0 + 0.004 * _noise_lp)   # piccola instabilita' della velocita'
			# fischio del planetario: 1o stadio (x13) con la sua 2a armonica, 2o stadio (x4,33)
			_ph1[s] = fmod(_ph1[s] + f * 13.0 * dt, 1.0)
			_ph2[s] = fmod(_ph2[s] + f * 4.33 * dt, 1.0)
			_ph3[s] = fmod(_ph3[s] + f * dt, 1.0)
			var giro: float = 1.0 + 0.25 * sin(_ph3[s] * TAU)   # modulazione una volta per giro
			var w1: float = sin(_ph1[s] * TAU)
			var whine: float = 0.55 * w1 + 0.18 * (2.0 * w1 * w1 - 1.0) + 0.30 * sin(_ph2[s] * TAU)
			smp += _a[s] * 0.16 * whine * giro
			# spazzole: rumore filtrato che sale coi giri (0,5 -> 3,5 kHz)
			var fc: float = minf(500.0 + f * 30.0, 6000.0)
			var g := 2.0 * sin(PI * fc * dt)
			var lo: float = _bp[s][0] + g * _bp[s][1]
			var hi: float = noise - lo - 0.5 * _bp[s][1]
			var bd: float = _bp[s][1] + g * hi
			_bp[s][0] = lo
			_bp[s][1] = bd
			smp += _b[s] * 0.10 * bd
			# catena: un piccolo "tic" per ogni dente che entra
			_dente[s] += tdente[s] * dt
			if _dente[s] >= 1.0:
				_dente[s] -= 1.0
				_tick[s] = 0.5 + 0.5 * _rng.randf()
			if _tick[s] > 0.001:
				smp += _tick[s] * 0.05 * noise * minf(1.0, tdente[s] / 40.0)
				_tick[s] *= 0.93
		# rombo delle ruote sul foam
		_rumble_a += (rumble_target - _rumble_a) * k
		_rumble += (noise - _rumble) * 0.025
		smp += _rumble * _rumble_a * 0.55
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
