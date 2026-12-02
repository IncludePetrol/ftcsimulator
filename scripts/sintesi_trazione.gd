class_name SintesiTrazione
extends RefCounted
## Suono della trazione: 2 motoriduttori goBILDA 5203 (19.2:1), catena, ruote sul foam.
## Sintetizzato a blocchi (un blocco per frame). Separato da AudioRobot per poterlo ascoltare
## fuori dal gioco: tests/audio_trazione.gd lo scrive in un file WAV.
##
## Da dove viene il suono di un motoriduttore vero:
##  - ingranaggi: ogni dente che entra in presa da' un piccolo colpo. Il 19.2:1 e' un planetario a
##    due stadi (3.7 x 5.2): ~12,4 colpi per giro del rotore nel primo stadio, ~2,2 nel secondo.
##    I colpi non sono tutti uguali (denti diversi, gioco, eccentricita') e crescono col carico;
##  - collettore e spazzole: ondulazione di coppia (6 per giro) e fruscio;
##  - il timbro "di metallo" non lo danno le onde ma le RISONANZE FISSE di scatola e telaio:
##    l'eccitazione passa da un banco di risonatori a frequenza fissa, che non segue i giri;
##  - le ruote: rombo sul foam, colpetti sulle giunture delle piastrelle (ogni 61 cm), rullini
##    delle omni anteriori.
## Per stare leggero (gira in GDScript, campione per campione) usa variabili locali nei cicli,
## decadimenti ricorsivi al posto di exp() e controlla le giunture una volta per blocco.

const SR := 24000.0
const M1 := 12.4          # colpi di dente per giro del rotore, 1o stadio
const M2 := 2.18          # 2o stadio
const MC := 6.0           # commutazioni per giro
const DECAD := 7.0        # smorzamento di un colpo nel tempo tra due denti
const MEDIA := 0.1427     # media di exp(-7x) su [0,1]: tolta per non avere componente continua
const PIASTRELLA := 0.6096
const RAGGIO := 0.048
const STONATURA := [1.0, 1.017]
# risonanze di scatola e telaio: [Hz, Q, guadagno]
const RISONANZE := [[610.0, 6.0, 0.55], [1240.0, 9.0, 1.0], [2280.0, 10.0, 0.75], [3700.0, 8.0, 0.4]]
# posizione delle 3 ruote di un lato lungo il robot (m), per le giunture
const RUOTE_OFF := [0.0, 0.16, 0.30]

# --- parametri (si impostano a ogni frame) ---
var giri := [0.0, 0.0]          # Hz del rotore [sx, dx]
var carico := [0.0, 0.0]        # 0..1 (corrente / corrente di stallo)
var alimentato := [false, false]
var v_ruota := [0.0, 0.0]       # m/s al bordo delle ruote motrici
var v_suolo := 0.0              # m/s del telaio
var volume := 1.0

# --- stato per motore ---
var _rng := RandomNumberGenerator.new()
var _f := PackedFloat32Array([0.0, 0.0])
var _amp := PackedFloat32Array([0.0, 0.0])
var _spz := PackedFloat32Array([0.0, 0.0])
var _p1 := PackedFloat32Array([0.0, 0.0])
var _p2 := PackedFloat32Array([0.0, 0.0])
var _pc := PackedFloat32Array([0.0, 0.0])
var _pm := PackedFloat32Array([0.0, 0.0])
var _e1 := PackedFloat32Array([0.0, 0.0])     # inviluppo del colpo in corso, 1o stadio
var _e2 := PackedFloat32Array([0.0, 0.0])
var _ec := PackedFloat32Array([0.0, 0.0])
var _d1 := PackedFloat32Array([1.0, 1.0])     # forza del dente in presa
var _d2 := PackedFloat32Array([1.0, 1.0])
var _hp := PackedFloat32Array([0.0, 0.0])
var _catena := PackedFloat32Array([0.0, 0.0])
var _dist := PackedFloat32Array([0.0, 0.0])
var _piastra := [[0, 0, 0], [0, 0, 0]]
# --- stato comune ---
var _tic := 0.0
var _cb := PackedFloat32Array()   # 4 risonatori x [b0, a1, a2]
var _ry := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])   # 4 x [y1, y2]
var _x1 := 0.0
var _x2 := 0.0
var _rombo_a := 0.0
var _rl1 := 0.0
var _rl2 := 0.0
var _rullini := 0.0
var _clic := 0.0
var _tonfo_t := 1.0
var _tonfo_a := 0.0
var _rum := PackedFloat32Array()
var _ecc := PackedFloat32Array()


func _init() -> void:
	_rng.seed = 5203
	for r in RISONANZE:
		var w0: float = TAU * r[0] / SR
		var alpha: float = sin(w0) / (2.0 * r[1])
		var a0 := 1.0 + alpha
		_cb.append_array([alpha / a0 * r[2], -2.0 * cos(w0) / a0, (1.0 - alpha) / a0])


## Genera n campioni (mono).
func genera(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	if _rum.size() != n:
		_rum.resize(n)
		_ecc.resize(n)
	_ecc.fill(0.0)
	for i in n:
		_rum[i] = _rng.randf() * 2.0 - 1.0
	for s in 2:
		_motore(s, n, out)
	_risonatori(n, out)
	_ruote(n, out)
	if volume != 1.0:
		for i in n:
			out[i] *= volume
	return out


func _motore(s: int, n: int, out: PackedFloat32Array) -> void:
	var dt := 1.0 / SR
	var tf: float = giri[s] * STONATURA[s]
	var load: float = carico[s]
	var vel := clampf(giri[s] / 100.0, 0.0, 1.0)
	var on := 1.0 if alimentato[s] else 0.35
	var ta := (0.25 * sqrt(vel) + 0.85 * pow(load, 0.7)) * on
	var tspz := (0.4 * vel + 0.7 * load) * on
	var f := _f[s]
	var amp := _amp[s]
	var spz := _spz[s]
	var passo_cat: float = absf(v_ruota[s]) / (TAU * RAGGIO) * 10.0 * dt
	# giunture delle piastrelle sotto le 3 ruote del lato (una volta per blocco basta)
	_dist[s] += absf(v_ruota[s]) * n * dt
	for k in 3:
		var idx := int(floor((_dist[s] + RUOTE_OFF[k] + 0.11 * s) / PIASTRELLA))
		if idx != _piastra[s][k]:
			_piastra[s][k] = idx
			_tonfo_t = 0.0
			_tonfo_a = clampf(absf(v_ruota[s]) / 1.2, 0.15, 1.0)
	if amp < 0.002 and spz < 0.002 and ta < 0.002 and tspz < 0.002 and passo_cat < 1e-5:
		_f[s] = tf
		return
	var p1 := _p1[s]
	var p2 := _p2[s]
	var pc := _pc[s]
	var pm := _pm[s]
	var e1 := _e1[s]
	var e2 := _e2[s]
	var ec := _ec[s]
	var d1 := _d1[s]
	var d2 := _d2[s]
	var hp := _hp[s]
	var cat := _catena[s]
	var tic := _tic
	# decadimenti per campione dei colpi (dai giri attuali: cambiano poco in un blocco)
	var fm := maxf(f, 0.5)
	var k1 := exp(-DECAD * fm * M1 * dt)
	var k2 := exp(-DECAD * fm * M2 * dt)
	var kc := exp(-DECAD * fm * MC * dt)
	var comm_k := 0.25 * (0.3 + load)
	var rng := _rng
	for i in n:
		var r := _rum[i]
		f += (tf - f) * 0.002
		amp += (ta - amp) * 0.0015
		spz += (tspz - spz) * 0.0015
		var fi := f * (1.0 + 0.003 * r) * dt
		p1 += fi * M1
		e1 *= k1
		if p1 >= 1.0:
			p1 -= 1.0
			e1 = 1.0
			d1 = 0.65 + 0.7 * rng.randf()
		p2 += fi * M2
		e2 *= k2
		if p2 >= 1.0:
			p2 -= 1.0
			e2 = 1.0
			d2 = 0.6 + 0.8 * rng.randf()
		pc += fi * MC
		ec *= kc
		if pc >= 1.0:
			pc -= 1.0
			ec = 1.0
		pm += fi / 3.7
		if pm >= 1.0:
			pm -= 1.0
		var wow := 1.0 + 0.22 * (4.0 * absf(pm - 0.5) - 1.0)    # eccentricita' dell'albero intermedio
		var denti := d1 * (e1 - MEDIA) + 0.7 * d2 * (e2 - MEDIA) + 0.35 * r * e1
		hp += (r - hp) * 0.35
		# catena 10T: un tic metallico per ogni dente
		cat += passo_cat
		if cat >= 1.0:
			cat -= 1.0
			tic = maxf(tic, 0.5 + 0.5 * rng.randf())
		_ecc[i] += amp * denti * wow + spz * comm_k * (ec - MEDIA)
		out[i] += spz * 0.14 * (r - hp) * (0.6 + 0.4 * ec)
	_f[s] = f
	_amp[s] = amp
	_spz[s] = spz
	_p1[s] = p1
	_p2[s] = p2
	_pc[s] = pc
	_pm[s] = pm
	_e1[s] = e1
	_e2[s] = e2
	_ec[s] = ec
	_d1[s] = d1
	_d2[s] = d2
	_hp[s] = hp
	_catena[s] = cat
	_tic = tic


## Banco di 4 risonatori (biquad passa-banda con ingresso in comune) + tic della catena.
func _risonatori(n: int, out: PackedFloat32Array) -> void:
	var b0 := _cb[0]
	var a1 := _cb[1]
	var a2 := _cb[2]
	var c0 := _cb[3]
	var c1 := _cb[4]
	var c2 := _cb[5]
	var g0 := _cb[6]
	var g1 := _cb[7]
	var g2 := _cb[8]
	var h0 := _cb[9]
	var h1 := _cb[10]
	var h2 := _cb[11]
	var y1 := _ry[0]
	var y2 := _ry[1]
	var z1 := _ry[2]
	var z2 := _ry[3]
	var u1 := _ry[4]
	var u2 := _ry[5]
	var w1 := _ry[6]
	var w2 := _ry[7]
	var x1 := _x1
	var x2 := _x2
	var tic := _tic
	var tic_g := 0.35 * clampf(absf(v_suolo) / 0.4, 0.2, 1.0)
	for i in n:
		var x := _ecc[i]
		if tic > 0.002:
			x += tic * tic_g * _rum[i]
			tic *= 0.9
		var dx := x - x2
		var ya := b0 * dx - a1 * y1 - a2 * y2
		y2 = y1
		y1 = ya
		var yb := c0 * dx - c1 * z1 - c2 * z2
		z2 = z1
		z1 = yb
		var yc := g0 * dx - g1 * u1 - g2 * u2
		u2 = u1
		u1 = yc
		var yd := h0 * dx - h1 * w1 - h2 * w2
		w2 = w1
		w1 = yd
		x2 = x1
		x1 = x
		out[i] += (ya + yb + yc + yd) * 1.8 + x * 0.18
	_ry = PackedFloat32Array([y1, y2, z1, z2, u1, u2, w1, w2])
	_x1 = x1
	_x2 = x2
	_tic = tic


## Ruote sul foam: rombo, rullini delle omni, tonfo sulle giunture.
func _ruote(n: int, out: PackedFloat32Array) -> void:
	var dt := 1.0 / SR
	var target := clampf(absf(v_suolo) / 1.5, 0.0, 1.0)
	if _rombo_a < 0.002 and target < 0.002 and _tonfo_t >= 0.12:
		return
	var ra := _rombo_a
	var l1 := _rl1
	var l2 := _rl2
	var rul := _rullini
	var clic := _clic
	var tt := _tonfo_t
	var passo_rul := absf(v_suolo) / (TAU * RAGGIO) * 10.0 * dt
	var kt := exp(-55.0 * dt)
	var env := _tonfo_a * 0.22 * exp(-55.0 * tt) if tt < 0.12 else 0.0
	var rng := _rng
	for i in n:
		var r := _rum[i]
		ra += (target - ra) * 0.001
		l1 += (r - l1) * 0.04
		l2 += (l1 - l2) * 0.04
		var sra := sqrt(ra)
		var o := l2 * sra * 0.4
		rul += passo_rul
		if rul >= 1.0:
			rul -= 1.0
			clic = 0.6 + 0.4 * rng.randf()
		if clic > 0.002:
			o += clic * 0.05 * r * sra
			clic *= 0.8
		if tt < 0.12:
			o += env * (sin(TAU * 95.0 * tt) + 0.5 * l1)
			env *= kt
			tt += dt
		out[i] += o
	_rombo_a = ra
	_rl1 = l1
	_rl2 = l2
	_rullini = rul
	_clic = clic
	_tonfo_t = tt
