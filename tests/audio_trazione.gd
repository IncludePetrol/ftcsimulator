extends SceneTree
## Scrive in un WAV il suono della trazione (SintesiTrazione) su un percorso di prova, per
## ascoltarlo fuori dal gioco:
##   godot --headless --path . -s res://tests/audio_trazione.gd -- C:/percorso/trazione.wav
## Modello semplice dei motori: velocita' che insegue la potenza (tau 0,25 s), corrente
## proporzionale alla differenza tra potenza e giri (forza contro-elettromotrice), freno a 0.

const SR := 24000
const WF := 99.8          # Hz del rotore a vuoto
const VMAX := 1.568
# [inizio s, potenza sx, potenza dx]
const PROGRAMMA := [
	[0.0, 0.0, 0.0],
	[0.5, 0.7, 0.7],      # avanti NORMAL
	[1.8, 1.0, 1.0],      # FAST
	[3.0, 0.0, 0.0],      # stop (freno)
	[3.8, 0.3, 0.3],      # SLOW
	[5.5, 0.0, 0.0],
	[6.0, 0.6, -0.6],     # rotazione sul posto
	[8.0, 0.0, 0.0],
	[8.5, -1.0, -1.0],    # indietro di colpo
	[9.2, 1.0, 1.0],      # e avanti di colpo
	[9.9, 0.0, 0.0],
	[11.0, 0.0, 0.0],
]


func _init() -> void:
	var out := "user://trazione.wav"
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	var syn := SintesiTrazione.new()
	var durata: float = PROGRAMMA[-1][0]
	var n := int(durata * SR)
	var w := [0.0, 0.0]   # frazione di velocita' -1..1
	var dati := PackedByteArray()
	dati.resize(n * 2)
	var picco := 0.0
	var tratto := 0
	var somma := 0.0
	var conta := 0
	var dt := 1.0 / SR
	var blocco := 400      # come un frame a 60 fps
	var t0 := Time.get_ticks_usec()
	var i := 0
	while i < n:
		var t := float(i) / SR
		while tratto + 1 < PROGRAMMA.size() and t >= PROGRAMMA[tratto + 1][0]:
			if conta > 0:
				print("  %4.1f s  RMS %.3f" % [PROGRAMMA[tratto][0], sqrt(somma / conta)])
			somma = 0.0
			conta = 0
			tratto += 1
		var m := mini(blocco, n - i)
		var bdt := m * dt
		var vs := 0.0
		for s in 2:
			var p: float = PROGRAMMA[tratto][1 + s]
			if p != 0.0:
				w[s] += (p - w[s]) * minf(1.0, bdt / 0.25)
				syn.carico[s] = clampf(absf(p - w[s]) * 1.1, 0.0, 1.0)
			else:
				w[s] += -w[s] * minf(1.0, bdt / 0.12)
				syn.carico[s] = clampf(absf(w[s]) * 0.6, 0.0, 1.0)
			syn.alimentato[s] = p != 0.0
			syn.giri[s] = absf(w[s]) * WF
			syn.v_ruota[s] = w[s] * VMAX
			vs += w[s] * VMAX / 2.0
		syn.v_suolo = absf(vs)
		var buf := syn.genera(m)
		for j in m:
			var x: float = buf[j] * 0.8 * 0.42
			picco = maxf(picco, absf(x))
			somma += x * x
			conta += 1
			dati.encode_s16((i + j) * 2, int(clampf(x, -1.0, 1.0) * 32000.0))
		i += m
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.data = dati
	wav.save_to_wav(out)
	print("scritto %s  (%.1f s, picco %.3f, calcolo %.0f ms)" % [out, durata, picco, ms])
	quit()
